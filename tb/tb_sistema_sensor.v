// tb_sistema_sensor.v
// Teste de SISTEMA: top completo angles_game_top (USE_SENSOR=1) ligado ao
// modelo comportamental do ADXL345, nas variantes de 3 e 4 fios executadas
// em paralelo (dois cenarios identicos). A inclinacao e roteirizada no
// modelo: ax=256*cos(t), ay=256*sin(t), az=0 (par XY, SW[8:7]=00), de modo
// que angle_live deve reproduzir t.
// Cenarios (por variante):
//   A init do sensor (devid_ok) e placa deitada (angle_valid=0) -> inclinada;
//   B calibracao SW[9] em IDLE (cXY---) e pares XY/XZ;
//   C confirmacao enquanto o angulo varia: usa player_lag (~15 amostras);
//   D reinicio SW[0] no meio da rodada (PLAYING -> IDLE);
//   E placa deitada durante PLAYING: displays com tracos, confirmacao usa o
//     ultimo valor valido; depois inclinada de novo (valid volta);
//   F timeout de 10 s (t_ds=100) sem confirmacao;
//   G partida completa de 3 rodadas (perfeito, erro de 10 graus e
//     suplementar 180-T) com pontuacao conferida pelo modelo de referencia
//     e total final; calibracao SW[9] durante PLAYING nao muda o estado.
// CLK_FREQ_HZ/ciclos do sensor reduzidos (so simulacao, como no demo):
// 1s de jogo = 5000 ciclos; amostra do sensor a cada ~230 ciclos.

`timescale 1ns / 1ps

module sensor_sys_scenario #(
    parameter SPI_3WIRE_P = 1
)(
    output reg        finished,
    output reg [31:0] errors_o
);
    localparam [2:0] S_IDLE         = 3'd0;
    localparam [2:0] S_WAIT_GEN     = 3'd1;
    localparam [2:0] S_SHOW_TARGET  = 3'd2;
    localparam [2:0] S_PLAYING      = 3'd3;
    localparam [2:0] S_ROUND_RESULT = 3'd4;
    localparam [2:0] S_FINAL        = 3'd5;

    reg clk;
    initial begin clk = 1'b0; forever #10 clk = ~clk; end

    reg [1:0] KEY;
    reg [9:0] SW;
    wire [7:0] HEX0, HEX1, HEX2, HEX3, HEX4, HEX5;
    wire [9:0] LEDR;
    wire gs_cs, gs_sclk;
    wire gs_sdi, gs_sdo;
    wire [2:1] gs_int;

    angles_game_top #(
        .USE_SENSOR(1), .SPI_3WIRE(SPI_3WIRE_P), .CLK_FREQ_HZ(5000),
        .SENSOR_POR_CYCLES(200), .SENSOR_POLL_CYCLES(100),
        .SENSOR_RETRY_CYCLES(2000), .SENSOR_TIMEOUT_CYCLES(5000),
        .SENSOR_WARMUP_CYCLES(200), .SPI_HALF_CYCLES(1)
    ) dut (
        .MAX10_CLK1_50(clk), .KEY(KEY), .SW(SW),
        .HEX0(HEX0), .HEX1(HEX1), .HEX2(HEX2),
        .HEX3(HEX3), .HEX4(HEX4), .HEX5(HEX5), .LEDR(LEDR),
        .GSENSOR_CS_N(gs_cs), .GSENSOR_SCLK(gs_sclk),
        .GSENSOR_SDI(gs_sdi), .GSENSOR_SDO(gs_sdo),
        .GSENSOR_INT(gs_int)
    );

    // SDI do FPGA (ou MOSI) e a linha SDIO em 3 fios; SDO so existe em 4 fios.
    adxl345_model model_u (
        .cs_n(gs_cs), .sclk(gs_sclk), .mosi_in(gs_sdi),
        .miso_out(gs_sdo), .sdio(gs_sdi), .enable_resp(1'b1)
    );
    assign gs_int = 2'b00;

    integer errors;
    integer nsamp;
    integer guard;
    reg [7:0] cap_player, cap_time, cap_target;

    initial begin
        errors = 0; nsamp = 0; finished = 1'b0; errors_o = 32'd0;
    end

    always @(posedge clk) begin
        if (dut.g_sensor.sens_sample_valid)
            nsamp = nsamp + 1;
    end

    // Captura os valores que a FSM realmente usou na pontuacao.
    always @(negedge clk) begin
        if (dut.u_game.sc_start) begin
            cap_player = dut.u_game.sc_player;
            cap_time   = dut.u_game.sc_time;
            cap_target = dut.target_angle;
        end
    end

    function [7:0] decode8;
        input [7:0] seg;
        begin
            case (~seg[6:0])
                7'h3F: decode8 = "0"; 7'h06: decode8 = "1";
                7'h5B: decode8 = "2"; 7'h4F: decode8 = "3";
                7'h66: decode8 = "4"; 7'h6D: decode8 = "5";
                7'h7D: decode8 = "6"; 7'h07: decode8 = "7";
                7'h7F: decode8 = "8"; 7'h6F: decode8 = "9";
                7'h77: decode8 = "A"; 7'h73: decode8 = "P";
                7'h38: decode8 = "L"; 7'h6E: decode8 = "Y";
                7'h50: decode8 = "r"; 7'h58: decode8 = "c";
                7'h40: decode8 = "-"; 7'h00: decode8 = " ";
                7'h36: decode8 = "X"; 7'h5D: decode8 = "Z";
                default: decode8 = "?";
            endcase
        end
    endfunction

    function integer absi;
        input integer v;
        begin absi = (v < 0) ? -v : v; end
    endfunction

    function integer err_of;
        input integer p;
        input integer t;
        integer e1, e2;
        begin
            e1 = absi(p - t);
            e2 = absi(p - (180 - t));
            err_of = (e2 < e1) ? e2 : e1;
        end
    endfunction

    // Modelo de referencia da pontuacao (docs/CONTRATO.md secao 3).
    function integer ref_score;
        input integer tgt;
        input integer ply;
        input integer tds;
        integer e;
        real pr, tf, w;
        begin
            e = err_of(ply, tgt);
            if (e >= 45) pr = 0.0;
            else pr = (1.0 - e / 45.0) * (1.0 - e / 45.0);
            tf = 1.0 - ((tds > 10) ? (tds - 10) / 90.0 : 0.0);
            if (tf < 0.0) tf = 0.0;
            if (tf > 1.0) tf = 1.0;
            w = 0.85 + 0.15 * tf;
            ref_score = $rtoi(1000.0 * pr * w + 0.5);
        end
    endfunction

    task fail;
        input [8*64-1:0] msg;
        begin
            errors = errors + 1;
            $display("[SPI %0d fios] FALHA: %0s (state=%0d live=%0d lag=%0d valid=%b t=%0t)",
                     (SPI_3WIRE_P ? 3 : 4), msg, dut.state, dut.player_live,
                     dut.player_lag, dut.player_valid, $time);
        end
    endtask

    task check;
        input cond;
        input [8*64-1:0] msg;
        begin
            if (!cond) fail(msg);
        end
    endtask

    task wait_rst;
        begin
            guard = 0;
            while ((dut.rst !== 1'b0) && (guard < 200000)) begin
                @(posedge clk); #1; guard = guard + 1;
            end
            check(dut.rst === 1'b0, "reset interno termina");
        end
    endtask

    task wait_state;
        input [2:0] wanted;
        begin
            guard = 0;
            while ((dut.state !== wanted) && (guard < 400000)) begin
                @(posedge clk); #1; guard = guard + 1;
            end
            if (dut.state !== wanted) fail("timeout esperando estado");
        end
    endtask

    task wait_samples;
        input integer n;
        integer start;
        begin
            start = nsamp;
            guard = 0;
            while (((nsamp - start) < n) && (guard < 400000)) begin
                @(posedge clk); #1; guard = guard + 1;
            end
            if ((nsamp - start) < n) fail("timeout esperando amostras do sensor");
        end
    endtask

    // Inclinacao roteirizada no plano XY: angulo conhecido deg.
    task set_angle;
        input integer deg;
        real rad;
        begin
            rad = deg * 3.14159265358979 / 180.0;
            model_u.data_x = $rtoi(256.0 * $cos(rad));
            model_u.data_y = $rtoi(256.0 * $sin(rad));
            model_u.data_z = 16'sd0;
        end
    endtask

    task set_flat;
        begin
            model_u.data_x = 16'sd0;
            model_u.data_y = 16'sd0;
            model_u.data_z = 16'sd256;
        end
    endtask

    // Espera live assentar em deg (+-1) e deixa lag/M a media acompanharem.
    task settle_angle;
        input integer deg;
        begin
            set_angle(deg);
            guard = 0;
            while ((!(dut.player_valid && (absi(dut.player_live - deg) <= 1)))
                   && (guard < 400000)) begin
                @(posedge clk); #1; guard = guard + 1;
            end
            check(dut.player_valid === 1'b1, "valid apos assentar no angulo");
            check(absi(dut.player_live - deg) <= 1, "live == angulo roteirizado");
            wait_samples(20);
            check(absi(dut.player_lag - deg) <= 1, "lag == angulo apos 20 amostras");
        end
    endtask

    task press_key;
        input integer idx;
        begin
            KEY[idx] = 1'b0;
            #4000;
            KEY[idx] = 1'b1;
            #4000;
        end
    endtask

    task pulse_sw0;
        begin
            SW[0] = 1'b1;
            #4000;
            SW[0] = 1'b0;
            #4000;
        end
    endtask

    // Confere round_score contra o modelo de referencia (tolerancia +-1)
    // usando os valores capturados no inicio da pontuacao.
    task check_score;
        input integer exp_player;
        input integer exp_err;
        integer exp_sc;
        begin
            exp_sc = ref_score(cap_target, cap_player, cap_time);
            check(absi(cap_player - exp_player) <= 1, "player usado == esperado (+-1)");
            check(err_of(cap_player, cap_target) == exp_err, "erro == esperado");
            check(absi(dut.round_score - exp_sc) <= 1, "round_score == modelo de referencia (+-1)");
            $display("[SPI %0d fios] rodada: alvo=%0d player=%0d t_ds=%0d score=%0d (ref=%0d)",
                     (SPI_3WIRE_P ? 3 : 4), cap_target, cap_player, cap_time,
                     dut.round_score, exp_sc);
        end
    endtask

    integer tgt, other, cand, s1, s2, s3, exp_total;
    reg [2:0] saved_state;

    initial begin
        KEY = 2'b11;
        SW  = 10'd0;
        cap_player = 8'd0; cap_time = 8'd0; cap_target = 8'd0;
        set_flat;

        $display("[SPI %0d fios] === tb_sistema_sensor: inicio ===", (SPI_3WIRE_P ? 3 : 4));
        wait_rst;

        // ---- A: init do sensor ----
        guard = 0;
        while ((dut.sens_init_done !== 1'b1) && (guard < 400000)) begin
            @(posedge clk); #1; guard = guard + 1;
        end
        check(dut.sens_init_done === 1'b1, "sens_init_done");
        check(dut.sens_devid_ok === 1'b1, "devid_ok (DEVID=0xE5)");
        check(dut.sens_devid === 8'hE5, "byte DEVID == E5");
        check(dut.sens_error === 1'b0, "sem sensor_error apos init");
        wait_samples(3);
        check(nsamp >= 1, "amostras do sensor chegando");

        // ---- B: deitada (valid=0) -> inclinada; calibracao em IDLE ----
        wait_samples(25);
        check(dut.player_valid === 1'b0, "placa deitada: angle_valid=0");
        SW[9] = 1'b1;   // modo calibracao
        #6000;
        check(decode8(dut.HEX5) === "c", "calibracao: HEX5='c'");
        check(decode8(dut.HEX4) === "X", "calibracao XY: HEX4='X'");
        check(decode8(dut.HEX3) === "Y", "calibracao XY: HEX3='Y'");
        check((decode8(dut.HEX2) === "-") && (decode8(dut.HEX1) === "-") &&
              (decode8(dut.HEX0) === "-"), "calibracao sem valid: HEX2..0='---'");
        check(dut.state === S_IDLE, "calibracao nao muda o estado (IDLE)");
        SW[9] = 1'b0;
        #4000;

        settle_angle(60);
        check(dut.player_valid === 1'b1, "inclinada: angle_valid volta a 1");
        SW[9] = 1'b1;
        #6000;
        check(decode8(dut.HEX2) === "0", "calibracao 60: centena 0");
        check(decode8(dut.HEX1) === "6", "calibracao 60: dezena 6");
        check(decode8(dut.HEX0) === "0", "calibracao 60: unidade 0");
        SW[9] = 1'b0;
        #4000;

        // Par XZ (SW[8:7]=01): ax=128, az=222 -> ~60 graus; ay e lixo.
        SW[7] = 1'b1;
        #4000;
        model_u.data_x = 16'sd128;
        model_u.data_y = 16'sd777;
        model_u.data_z = 16'sd222;
        wait_samples(40);
        check(dut.player_valid === 1'b1, "par XZ: valid");
        check(absi(dut.player_live - 60) <= 1, "par XZ: live ~= 60");
        SW[9] = 1'b1;
        #6000;
        check(decode8(dut.HEX4) === "X", "calibracao XZ: HEX4='X'");
        check(decode8(dut.HEX3) === "Z", "calibracao XZ: HEX3='Z'");
        // SW[8:7]=11 e' XY reservado (angle_calc): display tem de mostrar XY
        SW[8] = 1'b1;
        #4000;
        check(decode8(dut.HEX4) === "X", "calibracao 11=XY: HEX4='X'");
        check(decode8(dut.HEX3) === "Y", "calibracao 11=XY: HEX3='Y' (nao XZ)");
        SW[9] = 1'b0;
        SW[8] = 1'b0;
        SW[7] = 1'b0;
        #4000;

        // ---- C: confirmacao enquanto o angulo varia (usa player_lag) ----
        press_key(1);
        wait_state(S_SHOW_TARGET);
        tgt = dut.target_angle;
        settle_angle(tgt);
        wait_state(S_PLAYING);
        other = (tgt <= 90) ? tgt + 90 : tgt - 90;
        set_angle(other);
        wait_samples(6);
        check(absi(dut.player_lag - tgt) <= 2, "lag ainda ~= alvo apos virar a placa");
        check(absi(dut.player_live - tgt) >= 8, "live ja saiu do alvo (lag != live)");
        press_key(0);
        wait_state(S_ROUND_RESULT);
        check_score(tgt, 0);

        // ---- D: reinicio SW[0] no meio da rodada ----
        wait_state(S_SHOW_TARGET);       // rodada 2 comeca sozinha
        wait_state(S_PLAYING);
        pulse_sw0;
        wait_state(S_IDLE);
        check(dut.round === 2'd1, "SW[0] no meio: volta para a rodada 1");
        check(dut.total_score === 16'd0, "SW[0] no meio: total zerado");

        // ---- E: deitada durante PLAYING (tracos + ultimo valido) ----
        press_key(1);
        wait_state(S_SHOW_TARGET);
        tgt = dut.target_angle;
        settle_angle(tgt);
        wait_state(S_PLAYING);
        set_flat;
        wait_samples(25);
        check(dut.player_valid === 1'b0, "PLAYING deitada: player_valid=0");
        check(absi(dut.player_live - tgt) <= 1, "PLAYING deitada: mantem ultimo valido");
        check((decode8(dut.HEX2) === "-") && (decode8(dut.HEX1) === "-") &&
              (decode8(dut.HEX0) === "-"), "PLAYING deitada: HEX2..0='---'");
        press_key(0);                     // confirma sem valid: usa o ultimo lag
        wait_state(S_ROUND_RESULT);
        check_score(tgt, 0);
        settle_angle(45);                 // inclinada de novo
        check(dut.player_valid === 1'b1, "inclinada de novo: valid volta");
        pulse_sw0;
        wait_state(S_IDLE);

        // ---- F: timeout de 10 s ----
        press_key(1);
        wait_state(S_SHOW_TARGET);
        tgt = dut.target_angle;
        settle_angle(tgt);
        wait_state(S_PLAYING);
        wait_state(S_ROUND_RESULT);       // 10 s de jogo, sem confirmar
        check(dut.timeout === 1'b1, "timeout sinalizado");
        check(cap_time === 8'd100, "timeout: t_ds=100 na pontuacao");
        check_score(tgt, 0);
        pulse_sw0;
        wait_state(S_IDLE);

        // ---- G: partida completa de 3 rodadas ----
        press_key(1);

        // Rodada 1: perfeito
        wait_state(S_SHOW_TARGET);
        tgt = dut.target_angle;
        settle_angle(tgt);
        wait_state(S_PLAYING);
        saved_state = dut.state;
        SW[9] = 1'b1;                     // calibracao durante PLAYING
        #6000;
        check(dut.state === saved_state, "calibracao em PLAYING nao muda o estado");
        check(decode8(dut.HEX5) === "c", "calibracao em PLAYING: HEX5='c'");
        check(decode8(dut.HEX4) === "X", "calibracao em PLAYING: par XY");
        SW[9] = 1'b0;
        #4000;
        press_key(0);
        wait_state(S_ROUND_RESULT);
        check_score(tgt, 0);
        s1 = dut.round_score;
        check((cap_time <= 8'd10) ? (s1 == 1000) : (s1 >= 999),
              "rodada perfeita rapida = 1000");

        // Rodada 2: erro de 10 graus
        wait_state(S_SHOW_TARGET);
        tgt = dut.target_angle;
        cand = -1;
        for (other = 0; (other <= 180) && (cand < 0); other = other + 1)
            if (err_of(other, tgt) == 10) cand = other;
        check(cand >= 0, "existe angulo com erro 10 p/ o alvo da rodada 2");
        settle_angle(cand);
        wait_state(S_PLAYING);
        press_key(0);
        wait_state(S_ROUND_RESULT);
        check_score(cand, 10);
        s2 = dut.round_score;

        // Rodada 3: suplementar 180-T
        wait_state(S_SHOW_TARGET);
        tgt = dut.target_angle;
        settle_angle(180 - tgt);
        wait_state(S_PLAYING);
        press_key(0);
        wait_state(S_ROUND_RESULT);
        check_score(180 - tgt, 0);
        s3 = dut.round_score;

        wait_state(S_FINAL);
        exp_total = (s1 + s2 + s3) / 3;
        check(absi(dut.total_score - exp_total) <= 1, "total final == (s1+s2+s3)/3 (+-1)");
        $display("[SPI %0d fios] FINAL: s1=%0d s2=%0d s3=%0d total=%0d (esperado %0d)",
                 (SPI_3WIRE_P ? 3 : 4), s1, s2, s3, dut.total_score, exp_total);

        errors_o = errors[31:0];
        finished = 1'b1;
        if (errors == 0)
            $display("[SPI %0d fios] cenario OK", (SPI_3WIRE_P ? 3 : 4));
    end

    // Watchdog global do cenario.
    initial begin
        #200000000;
        $display("[SPI %0d fios] FALHA: watchdog do cenario", (SPI_3WIRE_P ? 3 : 4));
        errors_o = 32'd999;
        finished = 1'b1;
    end
endmodule

module tb_sistema_sensor;
    wire finished3, finished4;
    wire [31:0] errors3, errors4;

    sensor_sys_scenario #(.SPI_3WIRE_P(1)) scen3 (.finished(finished3), .errors_o(errors3));
    sensor_sys_scenario #(.SPI_3WIRE_P(0)) scen4 (.finished(finished4), .errors_o(errors4));

    initial begin
        $dumpfile("tb_sistema_sensor.vcd");
        $dumpvars(0, tb_sistema_sensor);
        $display("=== tb_sistema_sensor (3 fios + 4 fios) ===");
        wait (finished3 && finished4);
        #1000;
        if ((errors3 == 0) && (errors4 == 0)) begin
            $display("PASS");
        end else begin
            $display("FAIL (erros 3fios=%0d 4fios=%0d)", errors3, errors4);
            $fatal(1, "tb_sistema_sensor falhou");
        end
        $finish;
    end
endmodule
