// tb_demo_humano.v
// Partida "humana" de sistema (top completo + modelo ADXL345, 3 fios) com o
// debounce REAL de 20 ms do RTL exercitado com ruido:
//   - KEY[1], KEY[0] e SW[0] sao acionados com rajadas de bounce de alguns
//     ms (alternando a cada ~1,4 ms de jogo, 6 repeticoes) antes de assentar
//     no nivel final por tempo maior que o debounce. So uma transicao
//     limpa deve ser aceita (log/monitor mostra WAIT_GEN apos KEY[1]).
//   - Durante PLAYING o angulo gira continuamente: parte de 90 graus, vai
//     ate o alvo em ~2 s e oscila em torno dele (periodo 4 s, +-8 graus).
//     As confirmacoes acontecem ~4 s (t_ds ~ 40) e ~6 s (t_ds ~ 60) apos a
//     entrada em PLAYING, com a placa ainda variando — a pontuacao tem de
//     usar player_lag (angle_calc defasado), conferida contra o modelo de
//     referencia com o fator de tempo.
//   - O log imprime, por rodada, alvo/erro/t_ds/pontuacao (referencia) e
//     tambem as duracoes medidas de SHOW_TARGET/ROUND_RESULT (3,0 s exatos
//     em tempo de jogo: 300000 ns com CLK_FREQ_HZ=5000).
// Alvo: make -C sim demo_humano (tambem roda no make -C sim, via tb_*.v).

`timescale 1ns / 1ps

module tb_demo_humano;

    localparam [2:0] S_IDLE         = 3'd0;
    localparam [2:0] S_WAIT_GEN     = 3'd1;
    localparam [2:0] S_SHOW_TARGET  = 3'd2;
    localparam [2:0] S_PLAYING      = 3'd3;
    localparam [2:0] S_ROUND_RESULT = 3'd4;
    localparam [2:0] S_FINAL        = 3'd5;

    // 1 s de jogo = 5000 ciclos (CLK_FREQ_HZ=5000); ts de 100 ms = 500 ciclos.
    localparam integer CYC_3S = 15000;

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
        .USE_SENSOR(1), .SPI_3WIRE(1), .CLK_FREQ_HZ(5000),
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

    adxl345_model model_u (
        .cs_n(gs_cs), .sclk(gs_sclk), .mosi_in(gs_sdi),
        .miso_out(gs_sdo), .sdio(gs_sdi), .enable_resp(1'b1)
    );
    assign gs_int = 2'b00;

    integer errors = 0;
    integer guard;
    integer nsamp = 0;
    integer game_tenths = 0;

    reg [7:0] cap_player, cap_time, cap_target, cap_live, cap_lag;
    reg       saw_wait_gen = 1'b0;

    // Movimento "humano": ligado em PLAYING. human_cycles conta ciclos de
    // clock desde a ligacao (5000 ciclos = 1 s de jogo).
    reg     human_on = 1'b0;
    integer human_target = 90;
    integer human_cycles = 0;

    always @(posedge clk) begin
        if (dut.g_sensor.sens_sample_valid)
            nsamp = nsamp + 1;
        if (dut.tick_100ms)
            game_tenths = game_tenths + 1;
        if (dut.state === S_WAIT_GEN)
            saw_wait_gen = 1'b1;
    end

    always @(posedge clk) begin
        if (human_on) begin
            if ((human_cycles % 50) == 0) begin
                // angulo instantaneo do modelo (graus, par XY)
                if (human_cycles < 10000)
                    set_model_angle(90.0 + (human_target - 90.0) *
                                    (human_cycles / 10000.0));
                else
                    set_model_angle(human_target +
                        8.0 * $sin(6.28318530718 * (human_cycles - 10000) / 20000.0));
            end
            human_cycles = human_cycles + 1;
        end
    end

    // Valores que a FSM realmente usou na pontuacao (lag + instante).
    always @(negedge clk) begin
        if (dut.u_game.sc_start) begin
            cap_player = dut.u_game.sc_player;
            cap_time   = dut.u_game.sc_time;
            cap_target = dut.target_angle;
            cap_live   = dut.player_live;
            cap_lag    = dut.player_lag;
        end
    end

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

    task set_model_angle;
        input real deg;
        real rad;
        begin
            rad = deg * 3.14159265358979 / 180.0;
            model_u.data_x = $rtoi(256.0 * $cos(rad));
            model_u.data_y = $rtoi(256.0 * $sin(rad));
            model_u.data_z = 16'sd0;
        end
    endtask

    task check;
        input cond;
        input [8*64-1:0] msg;
        begin
            if (!cond) begin
                errors = errors + 1;
                $display("FALHA: %0s (state=%0s live=%0d lag=%0d t_ds=%0d)",
                         msg, state_name(dut.state), dut.player_live,
                         dut.player_lag, dut.time_ds);
            end else begin
                $display("OK   : %0s", msg);
            end
        end
    endtask

    // Dorme N ciclos de clock (atribuicoes sempre #1 apos a borda).
    task wait_cycles;
        input integer n;
        begin
            repeat (n) @(posedge clk);
            #1;
        end
    endtask

    task wait_state;
        input [2:0] wanted;
        begin
            guard = 0;
            while ((dut.state !== wanted) && (guard < 400000)) begin
                @(posedge clk); #1; guard = guard + 1;
            end
            if (dut.state !== wanted) begin
                errors = errors + 1;
                $display("FALHA: timeout esperando estado %0s (atual %0s)",
                         state_name(wanted), state_name(dut.state));
            end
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
            if ((nsamp - start) < n) begin
                errors = errors + 1;
                $display("FALHA: timeout esperando amostras do sensor");
            end
        end
    endtask

    task settle_angle;
        input integer deg;
        begin
            set_model_angle(deg * 1.0);
            guard = 0;
            while ((!(dut.player_valid && (absi(dut.player_live - deg) <= 1)))
                   && (guard < 400000)) begin
                @(posedge clk); #1; guard = guard + 1;
            end
            check(dut.player_valid === 1'b1, "valid apos assentar no angulo");
            check(absi(dut.player_live - deg) <= 1, "live == angulo assentado");
            wait_samples(20);
            check(absi(dut.player_lag - deg) <= 1, "lag == angulo apos 20 amostras");
        end
    endtask

    // KEY[idx] pressionado (ativo-baixo) com bounce de alguns ms: 6 rajadas
    // de 7 ciclos (~1,4 ms de jogo) alternando antes de assentar pressionado
    // por 250 ciclos (50 ms de jogo > debounce de 20 ms = 100 ciclos), e o
    // mesmo bounce ao soltar. O debounce real do RTL deve aceitar uma
    // unica transicao.
    task press_key_bounce;
        input integer idx;
        integer b;
        begin
            for (b = 0; b < 6; b = b + 1) begin
                KEY[idx] = 1'b0; wait_cycles(7);
                KEY[idx] = 1'b1; wait_cycles(7);
            end
            KEY[idx] = 1'b0; wait_cycles(250);
            for (b = 0; b < 6; b = b + 1) begin
                KEY[idx] = 1'b1; wait_cycles(7);
                KEY[idx] = 1'b0; wait_cycles(7);
            end
            KEY[idx] = 1'b1; wait_cycles(150);
        end
    endtask

    // SW[0] alternado (0->1, depois 1->0) com o mesmo bounce de alguns ms.
    task pulse_sw0_bounce;
        integer b;
        begin
            for (b = 0; b < 6; b = b + 1) begin
                SW[0] = 1'b0; wait_cycles(7);
                SW[0] = 1'b1; wait_cycles(7);
            end
            SW[0] = 1'b1; wait_cycles(250);
            for (b = 0; b < 6; b = b + 1) begin
                SW[0] = 1'b0; wait_cycles(7);
                SW[0] = 1'b1; wait_cycles(7);
            end
            SW[0] = 1'b0; wait_cycles(150);
        end
    endtask

    // Duracao exata em tempo de jogo: 3,0 s = CYC_3S ciclos = 300000 ns.
    // Entrada/saida sao carimbadas pelo monitor na transicao de estado
    // (WAIT_GEN pode durar 1 ciclo e SHOW_TARGET comecar durante o bounce
    // da tecla, antes de qualquer wait_state do estimulador retornar).
    integer t_show_entry = 0, t_show_exit = 0;
    integer t_rr_entry   = 0, t_rr_exit   = 0;

    // which: 0 = SHOW_TARGET (t_show_*), 1 = ROUND_RESULT (t_rr_*).
    task check_duration;
        input integer which;
        input [8*64-1:0] msg;
        integer delta;
        begin
            // deixa o monitor (negedge) carimbar a transicao recem-ocorrida
            repeat (2) @(posedge clk);
            #1;
            delta = (which == 0) ? (t_show_exit - t_show_entry)
                                 : (t_rr_exit - t_rr_entry);
            check((delta >= 299000) && (delta <= 301000), msg);
            $display("     duracao medida: %0d ns (esperado 300000 ns = 3,0 s)", delta);
        end
    endtask

    // Confere a rodada recem-encerrada: pontuacao x referencia (com o fator
    // de tempo), erro com o player_lag capturado e prova de lag (live != lag
    // no clique, porque a placa ainda estava variando).
    task check_round;
        input integer rodada;
        input integer tds_min;
        input integer tds_max;
        input integer score_out;
        integer exp_sc;
        integer e;
        begin
            exp_sc = ref_score(cap_target, cap_player, cap_time);
            e = err_of(cap_player, cap_target);
            check((cap_time >= tds_min) && (cap_time <= tds_max),
                  "t_ds da confirmacao na janela esperada");
            check(absi(score_out - exp_sc) <= 1,
                  "score == modelo de referencia (+-1, com fator de tempo)");
            check(absi(cap_live - cap_player) >= 3,
                  "confirmacao em movimento: live != lag usado (player_lag)");
            $display("RODADA %0d: alvo=%0d erro=%0d t_ds=%0d score=%0d ref=%0d live_no_clique=%0d lag_usado=%0d",
                     rodada, cap_target, e, cap_time, score_out, exp_sc,
                     cap_live, cap_player);
        end
    endtask

    // Joga uma rodada humana: espera SHOW_TARGET, confere duracao exata,
    // assenta em 90 graus, entra em PLAYING, gira 90->alvo (~2 s) com
    // oscilacao, confirma com bounce apos hold_cycles e confere a rodada.
    task play_human_round;
        input integer rodada;
        input integer hold_cycles;
        input integer tds_min;
        input integer tds_max;
        output integer score_out;
        integer tgt;
        begin
            wait_state(S_SHOW_TARGET);
            if (rodada > 1)
                check_duration(1, "ROUND_RESULT anterior dura exatos 3,0 s");
            tgt = dut.target_angle;
            settle_angle(90);
            wait_state(S_PLAYING);
            check_duration(0, "SHOW_TARGET dura exatos 3,0 s");
            check(dut.time_ds === 8'd0, "PLAYING entra com t_ds=0 exato");
            human_target  = tgt;
            human_cycles  = 0;
            human_on      = 1'b1;
            wait_cycles(hold_cycles);
            $display("--- rodada %0d: confirmando em movimento (t_ds=%0d live=%0d lag=%0d) ---",
                     rodada, dut.time_ds, dut.player_live, dut.player_lag);
            press_key_bounce(0);
            human_on = 1'b0;
            wait_state(S_ROUND_RESULT);
            score_out = dut.round_score;
            check_round(rodada, tds_min, tds_max, score_out);
            // volta para 90 durante ROUND_RESULT/SHOW_TARGET seguintes
            settle_angle(90);
            if (rodada == 1) begin
                wait_state(S_SHOW_TARGET);
                check_duration(1, "ROUND_RESULT dura exatos 3,0 s");
            end
        end
    endtask

    // Monitor de log/transicoes em negedge (estado estavel no meio do
    // ciclo; WAIT_GEN dura 1 ciclo inteiro e nao pode ser perdido).
    // Carimba entrada/saida de SHOW_TARGET e ROUND_RESULT p/ as duracoes.
    reg [2:0] prev_state = 3'd7;
    always @(negedge clk) begin
        if (dut.state !== prev_state) begin
            $display("[t=%0.3f s] %0s rodada=%0d alvo=%0d live=%0d lag=%0d t_ds=%0d pts=%0d",
                     game_tenths / 10.0, state_name(dut.state), dut.round,
                     dut.target_angle, dut.player_live, dut.player_lag,
                     dut.time_ds, dut.round_score);
            if (dut.state === S_SHOW_TARGET)
                t_show_entry = $time;
            if ((dut.state === S_PLAYING) && (prev_state === S_SHOW_TARGET))
                t_show_exit = $time;
            if (dut.state === S_ROUND_RESULT)
                t_rr_entry = $time;
            // ROUND_RESULT sai via WAIT_GEN (rodadas 1-2) ou FINAL (rodada 3)
            if (((dut.state === S_WAIT_GEN) || (dut.state === S_SHOW_TARGET) ||
                 (dut.state === S_FINAL)) &&
                (prev_state === S_ROUND_RESULT))
                t_rr_exit = $time;
            prev_state = dut.state;
        end
    end

    integer tgt_tmp, s1, s2, s3, exp_total;

    initial begin
        $dumpfile("tb_demo_humano.vcd");
        $dumpvars(0, tb_demo_humano);
        $display("=== DEMO HUMANO: bounce real (debounce 20 ms) + giro continuo ===");
        KEY = 2'b11;
        SW  = 10'd0;
        cap_player = 8'd0; cap_time = 8'd0; cap_target = 8'd0;
        cap_live = 8'd0; cap_lag = 8'd0;
        set_model_angle(90.0);

        // reset de power-on + init do sensor
        guard = 0;
        while ((dut.rst !== 1'b0) && (guard < 200000)) begin
            @(posedge clk); #1; guard = guard + 1;
        end
        check(dut.rst === 1'b0, "reset interno termina");
        guard = 0;
        while ((dut.sens_init_done !== 1'b1) && (guard < 400000)) begin
            @(posedge clk); #1; guard = guard + 1;
        end
        check(dut.sens_init_done === 1'b1, "sens_init_done");
        check(dut.sens_devid_ok === 1'b1, "devid_ok (DEVID=0xE5)");

        // 1) SW[0] com bounce em IDLE: reinicia sem gerar partida.
        pulse_sw0_bounce;
        wait_state(S_IDLE);
        check(dut.state === S_IDLE, "SW[0] com bounce: permanece/devolve a IDLE");

        // 2) KEY[1] com bounce -> WAIT_GEN (debounce real) -> SHOW_TARGET.
        saw_wait_gen = 1'b0;
        press_key_bounce(1);
        check(saw_wait_gen === 1'b1, "KEY[1] com bounce: WAIT_GEN alcancado");
        wait_state(S_SHOW_TARGET);

        // 3) SW[0] com bounce no meio do SHOW_TARGET -> IDLE.
        pulse_sw0_bounce;
        wait_state(S_IDLE);
        check(dut.round === 2'd1, "SW[0] com bounce no SHOW: rodada 1 de novo");

        // 4) KEY[1] com bounce inicia a partida humana (nova rodada 1).
        saw_wait_gen = 1'b0;
        press_key_bounce(1);
        check(saw_wait_gen === 1'b1, "KEY[1] com bounce: WAIT_GEN alcancado (partida)");

        // Rodada 1: giro 90->alvo + oscilacao, confirma ~4 s (t_ds ~ 40).
        play_human_round(1, 20000, 38, 42, s1);
        // Rodada 2: idem (~4 s). (SHOW_TARGET da rodada 2 ja comecou.)
        play_human_round(2, 20000, 38, 42, s2);
        // A rodada 2 terminou em ROUND_RESULT; a 3 comeca em SHOW_TARGET.
        human_on = 1'b0;
        // Rodada 3: confirmacao tardia ~6 s (t_ds ~ 60), ainda oscilando.
        play_human_round(3, 30000, 58, 62, s3);

        wait_state(S_FINAL);
        check_duration(1, "ROUND_RESULT final dura exatos 3,0 s");
        exp_total = (s1 + s2 + s3) / 3;
        check(absi(dut.total_score - exp_total) <= 1,
              "total final == (s1+s2+s3)/3 (+-1)");
        $display("FINAL: s1=%0d s2=%0d s3=%0d total=%0d (esperado %0d)",
                 s1, s2, s3, dut.total_score, exp_total);

        if (errors == 0) begin
            $display("PASS");
        end else begin
            $display("FAIL (%0d erro(s))", errors);
            $fatal(1, "tb_demo_humano falhou");
        end
        $finish;
    end

    // Watchdog global.
    initial begin
        #50000000;
        $display("FAIL: watchdog do cenario humano");
        $fatal(1, "tb_demo_humano: watchdog");
    end

endmodule
