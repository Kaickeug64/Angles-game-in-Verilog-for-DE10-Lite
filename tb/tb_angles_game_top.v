// tb_angles_game_top.v
// Testbench autoverificavel do top com angulo manual (USE_SENSOR=0).
// Usa CLK_FREQ_HZ reduzido para acelerar debounce e timers na simulacao.
// Verifica: reset, layout IDLE, autorepeat SW[2]/SW[3], start com KEY[1],
// tempo/LEDs em PLAYING, confirmacao com KEY[0] e reinicio por SW[0].

`timescale 1ns / 1ps

module tb_angles_game_top;

    localparam [2:0] S_IDLE         = 3'd0;
    localparam [2:0] S_WAIT_GEN     = 3'd1;
    localparam [2:0] S_SHOW_TARGET  = 3'd2;
    localparam [2:0] S_PLAYING      = 3'd3;
    localparam [2:0] S_ROUND_RESULT = 3'd4;
    localparam [2:0] S_FINAL        = 3'd5;

    localparam [4:0] CH_P     = 5'd11;
    localparam [4:0] CH_L     = 5'd12;
    localparam [4:0] CH_A     = 5'd10;
    localparam [4:0] CH_Y     = 5'd13;
    localparam [4:0] CH_BLANK = 5'd18;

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

    angles_game_top #(
        .USE_SENSOR(0),
        .CLK_FREQ_HZ(5000)
    ) dut (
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

    integer errors = 0;
    integer guard;
    integer angle_up;
    integer i;

    initial MAX10_CLK1_50 = 1'b0;
    always #10 MAX10_CLK1_50 = ~MAX10_CLK1_50; // 50 MHz

    task check;
        input condition;
        input [8*64-1:0] msg;
        begin
            if (!condition) begin
                $display("FALHA: %0s", msg);
                errors = errors + 1;
            end else begin
                $display("OK   : %0s", msg);
            end
        end
    endtask

    task wait_state;
        input [2:0] wanted;
        begin
            guard = 0;
            while ((dut.state !== wanted) && (guard < 200000)) begin
                @(posedge MAX10_CLK1_50);
                #1;
                guard = guard + 1;
            end
            if (dut.state !== wanted) begin
                $display("FALHA: timeout esperando estado %0d (atual %0d)", wanted, dut.state);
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

    task sw0_toggle;
        begin
            SW[0] = 1'b1;
            #5000;
            SW[0] = 1'b0;
            #5000;
        end
    endtask

    initial begin
        $dumpfile("tb_angles_game_top.vcd");
        $dumpvars(0, tb_angles_game_top);

        $display("=== Teste angles_game_top (angulo manual) ===");
        KEY = 2'b11;
        SW  = 10'd0;

        // Espera o reset de power-on terminar.
        wait (dut.rst == 1'b0);
        repeat (5) @(posedge MAX10_CLK1_50);
        #1;

        check(dut.state === S_IDLE, "reset -> IDLE");
        check(dut.manual_angle === 8'd90, "angulo manual inicia em 90");
        check(dut.player_live === 8'd90, "player_live = angulo manual");
        check(dut.player_lag === 8'd90, "player_lag = angulo manual");
        check(dut.player_valid === 1'b1, "player_valid = 1");
        check(dut.ch5 === CH_BLANK && dut.ch4 === CH_BLANK, "IDLE: HEX5-4 apagados");
        check(dut.ch3 === CH_P && dut.ch2 === CH_L &&
              dut.ch1 === CH_A && dut.ch0 === CH_Y, "IDLE: HEX3..0 = PLAY");

        // ---------- Autorepeat manual ----------
        SW[2] = 1'b1;
        #20000; // > debounce 20 ms (comprimido) + alguns passos de 40 ms
        SW[2] = 1'b0;
        #5000;
        angle_up = dut.manual_angle;
        check(angle_up > 90, "SW[2] sobe o angulo com autorepeat");
        check(angle_up <= 180, "angulo manual limitado a 180");

        SW[3] = 1'b1;
        #40000;
        SW[3] = 1'b0;
        #5000;
        check(dut.manual_angle < angle_up, "SW[3] desce o angulo");

        // SW0 reinicia o angulo para 90.
        sw0_toggle;
        wait_state(S_IDLE);
        check(dut.manual_angle === 8'd90, "SW[0] reinicia angulo em 90");

        // ---------- Inicio com KEY[1] ----------
        press_key(1);
        wait_state(S_SHOW_TARGET);
        check(dut.state === S_SHOW_TARGET, "KEY[1] -> SHOW_TARGET");
        check(dut.round === 2'd1, "primeira rodada = 1");
        check(dut.target_angle <= 8'd180, "alvo em 0..180");
        check(dut.ch5 === CH_BLANK, "SHOW_TARGET: HEX5 apagado");

        // ---------- SHOW_TARGET 3 s -> PLAYING ----------
        wait_state(S_PLAYING);
        check(dut.state === S_PLAYING, "SHOW_TARGET 3 s -> PLAYING");
        check(dut.time_ds === 8'd0, "PLAYING inicia com t_ds=0");
        check(LEDR === 10'h3FF, "PLAYING: barra de tempo cheia no inicio");

        // Avanca ate 5 s; a barra de tempo ja deve ter apagado os 5 LEDs baixos.
        guard = 0;
        while ((dut.time_ds < 8'd50) && (guard < 200000)) begin
            @(posedge MAX10_CLK1_50);
            #1;
            guard = guard + 1;
        end
        check(dut.time_ds >= 8'd50, "tempo avanca em decimos de segundo");
        check(LEDR[4:0] === 5'b00000, "LEDR apaga um LED por segundo");

        // Confirmacao: usa player_lag e vai para ROUND_RESULT.
        press_key(0);
        wait_state(S_ROUND_RESULT);
        check(dut.state === S_ROUND_RESULT, "KEY[0] -> ROUND_RESULT");
        check(dut.round_score <= 16'd1000, "pontuacao da rodada 0..1000");

        // Reinicio no meio do resultado.
        sw0_toggle;
        wait_state(S_IDLE);
        check(dut.state === S_IDLE, "SW[0] reinicia em ROUND_RESULT");
        check(dut.round === 2'd1, "reinicio volta para rodada 1");
        check(dut.total_score === 16'd0, "reinicio zera total");

        if (errors == 0)
            $display("=== TODOS OS TESTES PASSARAM ===");
        else
            $display("=== %0d TESTE(S) FALHARAM ===", errors);

        $finish;
    end

endmodule
