// tb_demo_partida.v
// Demonstracao de uma partida completa de 3 rodadas no top angles_game_top.
// Imprime uma linha a cada mudanca relevante (estado/rodada/alvo e a cada
// segundo de PLAYING), decodificando HEX0..HEX5 de volta para caracteres.
// Inclui um reinicio (SW[0]) no meio de uma rodada antes da partida completa.
// Gera tb_demo_partida.vcd com estado, alvo, angulo, tempo e pontuacao.
//
// Usa CLK_FREQ_HZ reduzido para comprimir o tempo de simulacao mantendo a
// mesma logica do hardware (o RTL e o mesmo; so o divisor de ticks muda).
//
// Com -DDEMO_SENSOR (alvo `make -C sim demo_sensor`) o mesmo TB demonstra a
// partida do SISTEMA com sensor: top USE_SENSOR=1 (3 fios) ligado ao modelo
// do ADXL345, inclinacao roteirizada no modelo, mesmas linhas de log do P1
// ([t=...] ESTADO rodada N HEX=[...] LEDR=...) e VCD tb_demo_sensor.vcd.

`timescale 1ns / 1ps

module tb_demo_partida;

    localparam [2:0] S_IDLE         = 3'd0;
    localparam [2:0] S_WAIT_GEN     = 3'd1;
    localparam [2:0] S_SHOW_TARGET  = 3'd2;
    localparam [2:0] S_PLAYING      = 3'd3;
    localparam [2:0] S_ROUND_RESULT = 3'd4;
    localparam [2:0] S_FINAL        = 3'd5;

    reg         MAX10_CLK1_50;
    reg  [1:0]  KEY;
    reg  [9:0]  SW;
    wire [7:0]  HEX0, HEX1, HEX2, HEX3, HEX4, HEX5;
    wire [9:0]  LEDR;
    wire        GSENSOR_CS_N;
    wire        GSENSOR_SCLK;
    wire        GSENSOR_SDI;
    wire        GSENSOR_SDO;
    wire [2:1]  GSENSOR_INT;

`ifdef DEMO_SENSOR
    angles_game_top #(
        .USE_SENSOR(1), .SPI_3WIRE(1),
        .CLK_FREQ_HZ(5000),
        .SENSOR_POR_CYCLES(200), .SENSOR_POLL_CYCLES(100),
        .SENSOR_RETRY_CYCLES(2000), .SENSOR_TIMEOUT_CYCLES(5000),
        .SENSOR_WARMUP_CYCLES(200), .SPI_HALF_CYCLES(1)
    ) dut (
`else
    angles_game_top #(
        .USE_SENSOR(0),
        .CLK_FREQ_HZ(5000)
    ) dut (
`endif
        .MAX10_CLK1_50(MAX10_CLK1_50),
        .KEY(KEY),
        .SW(SW),
        .HEX0(HEX0), .HEX1(HEX1), .HEX2(HEX2),
        .HEX3(HEX3), .HEX4(HEX4), .HEX5(HEX5),
        .LEDR(LEDR),
        .GSENSOR_CS_N(GSENSOR_CS_N),
        .GSENSOR_SCLK(GSENSOR_SCLK),
        .GSENSOR_SDI(GSENSOR_SDI),
        .GSENSOR_SDO(GSENSOR_SDO),
        .GSENSOR_INT(GSENSOR_INT)
    );

`ifdef DEMO_SENSOR
    // Modelo comportamental do ADXL345 (3 fios: SDIO = GSENSOR_SDI).
    adxl345_model model_u (
        .cs_n(GSENSOR_CS_N), .sclk(GSENSOR_SCLK), .mosi_in(GSENSOR_SDI),
        .miso_out(GSENSOR_SDO), .sdio(GSENSOR_SDI), .enable_resp(1'b1)
    );
    assign GSENSOR_INT = 2'b00;

    integer sensor_nsamp = 0;
    always @(posedge MAX10_CLK1_50) begin
        if (dut.g_sensor.sens_sample_valid)
            sensor_nsamp = sensor_nsamp + 1;
    end
`endif

    integer game_tenths = 0;
    integer guard;
    integer errors = 0;

    reg [2:0] prev_state = 3'd7;
    reg [1:0] prev_round = 2'd0;
    reg [7:0] prev_target = 8'd0;
    reg       prev_alt = 1'b0;

    initial MAX10_CLK1_50 = 1'b0;
    always #10 MAX10_CLK1_50 = ~MAX10_CLK1_50; // 50 MHz

    // ---------- Decodificacao inversa do 7-seg (ativo baixo) ----------
    function [7:0] decode;
        input [7:0] seg;
        begin
            case (~seg[6:0])
                7'h3F: decode = "0";
                7'h06: decode = "1";
                7'h5B: decode = "2";
                7'h4F: decode = "3";
                7'h66: decode = "4";
                7'h6D: decode = "5";
                7'h7D: decode = "6";
                7'h07: decode = "7";
                7'h7F: decode = "8";
                7'h6F: decode = "9";
                7'h77: decode = "A";
                7'h73: decode = "P";
                7'h38: decode = "L";
                7'h6E: decode = "Y";
                7'h50: decode = "r";
                7'h58: decode = "c";
                7'h40: decode = "-";
                7'h00: decode = " ";
                7'h79: decode = "E";
                default: decode = "?";
            endcase
        end
    endfunction

    // 'S' compartilha o padrao com '5'; no FINAL ele aparece em HEX5.
    function [7:0] decode_hex5;
        input [7:0] seg;
        input [2:0] st;
        begin
            if ((st === S_FINAL) && (seg[6:0] === ~7'h6D))
                decode_hex5 = "S";
            else
                decode_hex5 = decode(seg);
        end
    endfunction

    function [8*12-1:0] state_name;
        input [2:0] s;
        begin
            case (s)
                S_IDLE:         state_name = "IDLE";
                S_WAIT_GEN:     state_name = "WAIT_GEN";
                S_SHOW_TARGET:  state_name = "SHOW_TARGET";
                S_PLAYING:      state_name = "PLAYING";
                S_ROUND_RESULT: state_name = "ROUND_RESULT";
                S_FINAL:        state_name = "FINAL";
                default:        state_name = "?";
            endcase
        end
    endfunction

    task print_line;
        begin
            $display("[t=%0.3f s] %0s rodada %0d HEX=[ %c%c%c | %c%c%c ] LEDR=%b alvo=%0d ang=%0d t_ds=%0d pts=%0d",
                     game_tenths / 10.0,
                     state_name(dut.state),
                     dut.round,
                     decode_hex5(dut.HEX5, dut.state),
                     decode(dut.HEX4), decode(dut.HEX3),
                     decode(dut.HEX2), decode(dut.HEX1), decode(dut.HEX0),
                     dut.LEDR,
                     dut.target_angle, dut.player_live, dut.time_ds, dut.round_score);
        end
    endtask

    // Relogio virtual do jogo (1 unidade = 100 ms).
    always @(posedge MAX10_CLK1_50) begin
        if (dut.tick_100ms)
            game_tenths <= game_tenths + 1;
    end

    // Monitor: imprime em mudanca de estado/rodada/alvo ou a cada segundo
    // durante PLAYING.
    always @(posedge MAX10_CLK1_50) begin
        if ((dut.state !== prev_state) ||
            (dut.round !== prev_round) ||
            (dut.target_angle !== prev_target) ||
            ((dut.state === S_PLAYING) && dut.tick_1s) ||
            ((dut.state === S_ROUND_RESULT) && (dut.result_alt !== prev_alt))) begin
            #1;
            print_line;
            prev_state  = dut.state;
            prev_round  = dut.round;
            prev_target = dut.target_angle;
            prev_alt    = dut.result_alt;
        end
    end

    // ---------- Estimulos ----------
    task wait_rst;
        begin
            wait (dut.rst == 1'b0);
            repeat (5) @(posedge MAX10_CLK1_50);
            #1;
        end
    endtask

    task wait_state;
        input [2:0] wanted;
        begin
            guard = 0;
            while ((dut.state !== wanted) && (guard < 500000)) begin
                @(posedge MAX10_CLK1_50);
                #1;
                guard = guard + 1;
            end
            if (dut.state !== wanted) begin
                $display("DEMO FALHA: timeout esperando estado %0d", wanted);
                errors = errors + 1;
            end
        end
    endtask

    task press_key;
        input integer idx;
        begin
            KEY[idx] = 1'b0;
            #5000;
            KEY[idx] = 1'b1;
            #5000;
        end
    endtask

    task restart_game;
        begin
            SW[0] = 1'b1;
            #5000;
            SW[0] = 1'b0;
            #5000;
            wait_state(S_IDLE);
        end
    endtask

    task move_angle_to;
        input integer tgt;
        begin
`ifdef DEMO_SENSOR
            // Inclina a placa simulada (modelo) ate o angulo desejado e
            // espera a media movel + o lag assentarem (~35 amostras).
            model_u.data_x = $rtoi(256.0 * $cos(tgt * 3.14159265358979 / 180.0));
            model_u.data_y = $rtoi(256.0 * $sin(tgt * 3.14159265358979 / 180.0));
            model_u.data_z = 16'sd0;
            guard = 0;
            while ((!(dut.player_valid &&
                      ((dut.player_live >= tgt - 1) && (dut.player_live <= tgt + 1))))
                   && (guard < 500000)) begin
                @(posedge MAX10_CLK1_50);
                #1;
                guard = guard + 1;
            end
            // Espera o lag acompanhar (15 amostras) ate a confirmacao sair exata.
            guard = 0;
            while ((guard < 200000) &&
                   !((dut.player_lag >= tgt - 1) && (dut.player_lag <= tgt + 1))) begin
                @(posedge MAX10_CLK1_50);
                #1;
                guard = guard + 1;
            end
            if (!((dut.player_live >= tgt - 1) && (dut.player_live <= tgt + 1))) begin
                $display("DEMO FALHA: nao alcancou angulo %0d", tgt);
                errors = errors + 1;
            end
`else
            guard = 0;
            if (dut.player_live < tgt)
                SW[2] = 1'b1;
            else if (dut.player_live > tgt)
                SW[3] = 1'b1;

            while ((dut.player_live !== tgt[7:0]) && (guard < 500000)) begin
                @(posedge MAX10_CLK1_50);
                #1;
                guard = guard + 1;
            end

            SW[2] = 1'b0;
            SW[3] = 1'b0;
            #5000;

            if (dut.player_live !== tgt[7:0]) begin
                $display("DEMO FALHA: nao alcancou angulo %0d", tgt);
                errors = errors + 1;
            end
`endif
        end
    endtask

    // Joga uma rodada: espera SHOW_TARGET, vai ao alvo, espera PLAYING,
    // confirma e espera ROUND_RESULT.
    task play_round;
        begin
            wait_state(S_SHOW_TARGET);
            move_angle_to(dut.target_angle);
            wait_state(S_PLAYING);
            press_key(0);
            wait_state(S_ROUND_RESULT);
        end
    endtask

    // Como play_round, mas indo para um angulo dado (demo com sensor).
    task play_round_to;
        input integer ang;
        begin
            wait_state(S_SHOW_TARGET);
            move_angle_to(ang);
            wait_state(S_PLAYING);
            press_key(0);
            wait_state(S_ROUND_RESULT);
        end
    endtask

`ifdef DEMO_SENSOR
    // ---------- Demo do sistema com sensor (modelo do ADXL345) ----------
    integer demo_tgt;
    initial begin
        $dumpfile("tb_demo_sensor.vcd");
        $dumpvars(0, tb_demo_partida);

        $display("=== DEMO: partida completa de 3 rodadas (sensor ADXL345, 3 fios) ===");
        KEY = 2'b11;
        SW  = 10'd0;
        model_u.data_x = 16'sd0;
        model_u.data_y = 16'sd256;   // comeca a 90 graus no plano XY
        model_u.data_z = 16'sd0;

        wait_rst;
        guard = 0;
        while ((dut.sens_init_done !== 1'b1) && (guard < 500000)) begin
            @(posedge MAX10_CLK1_50);
            #1;
            guard = guard + 1;
        end
        $display("--- sensor: init_done=%b devid_ok=%b devid=%h amostras=%0d ---",
                 dut.sens_init_done, dut.sens_devid_ok, dut.sens_devid, sensor_nsamp);

        press_key(1);                 // inicia a partida (rodada 1)

        play_round_to(dut.target_angle); // rodada 1: perfeito no alvo
        // Rodada 2: alvo + 10 graus (ou -10 se passar de 180)
        wait_state(S_SHOW_TARGET);
        demo_tgt = dut.target_angle;
        play_round_to((demo_tgt <= 170) ? demo_tgt + 10 : demo_tgt - 10);
        // Rodada 3: suplementar 180-T
        wait_state(S_SHOW_TARGET);
        demo_tgt = dut.target_angle;
        play_round_to(180 - demo_tgt);

        wait_state(S_FINAL);
        #20000;                       // deixa o display final estabilizar

        $display("=== DEMO CONCLUIDA: total final = %0d ===", dut.total_score);

        if (errors == 0)
            $display("=== TODOS OS TESTES PASSARAM ===");
        else
            $display("=== %0d TESTE(S) FALHARAM ===", errors);

        $finish;
    end
`else
    initial begin
        $dumpfile("tb_demo_partida.vcd");
        $dumpvars(0, tb_demo_partida);

        $display("=== DEMO: partida completa de 3 rodadas (angulo manual) ===");
        KEY = 2'b11;
        SW  = 10'd0;

        wait_rst;

        // ---------- Partida preliminar: reinicio no meio da rodada 2 ----------
        $display("--- partida preliminar (sera reiniciada) ---");
        press_key(1);                 // gera alvo da rodada 1
        play_round;                   // rodada 1 completa
        wait_state(S_SHOW_TARGET);    // rodada 2
        wait_state(S_PLAYING);
        // Deixa correr ~1 s e reinicia no meio da rodada.
        guard = 0;
        while ((dut.time_ds < 8'd10) && (guard < 200000)) begin
            @(posedge MAX10_CLK1_50);
            #1;
            guard = guard + 1;
        end
        $display("--- reinicio no meio da rodada 2 ---");
        restart_game;

        // ---------- Partida completa de 3 rodadas ----------
        $display("--- partida completa de 3 rodadas ---");
        press_key(1);                 // inicia a nova partida (rodada 1)

        play_round;                   // rodada 1
        wait_state(S_SHOW_TARGET);
        play_round;                   // rodada 2
        wait_state(S_SHOW_TARGET);
        play_round;                   // rodada 3

        wait_state(S_FINAL);
        #20000;                       // deixa o display final estabilizar

        $display("=== DEMO CONCLUIDA: total final = %0d ===", dut.total_score);

        if (errors == 0)
            $display("=== TODOS OS TESTES PASSARAM ===");
        else
            $display("=== %0d TESTE(S) FALHARAM ===", errors);

        $finish;
    end
`endif

endmodule
