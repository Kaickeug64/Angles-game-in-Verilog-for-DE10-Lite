// tb_game_fsm.v
// Testbench autoverificavel da FSM do jogo.
// Cobre: partida completa, reset no meio de rodada, timeout, confirmacao
// rapida, 3 rodadas e partida seguida de outra. Inclui asserts de tempo
// exato: SHOW_TARGET e ROUND_RESULT so saem no 30o tick_100ms apos a
// entrada (3,0 s), e ticks avulsos antes da entrada nao contam.

`timescale 1ns / 1ps

module tb_game_fsm;

    localparam [2:0] S_IDLE         = 3'd0;
    localparam [2:0] S_WAIT_GEN     = 3'd1;
    localparam [2:0] S_SHOW_TARGET  = 3'd2;
    localparam [2:0] S_PLAYING      = 3'd3;
    localparam [2:0] S_ROUND_RESULT = 3'd4;
    localparam [2:0] S_FINAL        = 3'd5;

    reg        clk, rst;
    reg        key_gen, key_confirm, sw_restart;
    reg        tick_100ms, tick_1s;
    reg  [7:0] player_lag;
    reg  [7:0] rng_angle;
    wire [2:0] state;
    wire [1:0] round;
    wire [7:0] target;
    wire [7:0] time_ds;
    wire [15:0] round_score;
    wire [15:0] total;
    wire        timeout;
    wire        tick_resync;

    integer errors = 0;
    integer i;
    integer guard;

    game_fsm dut (
        .clk           (clk),
        .rst           (rst),
        .key_gen       (key_gen),
        .key_confirm   (key_confirm),
        .sw_restart    (sw_restart),
        .tick_100ms    (tick_100ms),
        .tick_1s       (tick_1s),
        .player_lag    (player_lag),
        .rng_angle     (rng_angle),
        .state         (state),
        .round         (round),
        .target        (target),
        .time_ds       (time_ds),
        .round_score   (round_score),
        .total         (total),
        .timeout       (timeout),
        .tick_resync   (tick_resync)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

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

    task keygen_press;
        begin
            key_gen = 1'b1;
            @(posedge clk);
            #1;
            key_gen = 1'b0;
        end
    endtask

    task confirm_press;
        begin
            key_confirm = 1'b1;
            @(posedge clk);
            #1;
            key_confirm = 1'b0;
        end
    endtask

    task restart_press;
        begin
            sw_restart = 1'b1;
            @(posedge clk);
            #1;
            sw_restart = 1'b0;
        end
    endtask

    task tick100;
        begin
            tick_100ms = 1'b1;
            @(posedge clk);
            #1;
            tick_100ms = 1'b0;
        end
    endtask

    task tick1;
        begin
            tick_100ms = 1'b1;
            tick_1s = 1'b1;
            @(posedge clk);
            #1;
            tick_100ms = 1'b0;
            tick_1s = 1'b0;
        end
    endtask

    task wait_state;
        input [2:0] wanted;
        begin
            guard = 0;
            while ((state !== wanted) && (guard < 5000)) begin
                @(posedge clk);
                #1;
                guard = guard + 1;
            end
            if (state !== wanted) begin
                $display("FALHA: timeout esperando estado %0d (atual %0d)", wanted, state);
                errors = errors + 1;
            end
        end
    endtask

    // 1 s de jogo = 10 ticks de 100 ms (tick_1s junto no 10o, como no
    // clk_tick_gen real). A FSM conta decimos desde a entrada no estado.
    task advance_seconds;
        input integer n;
        integer k;
        begin
            for (k = 0; k < (n * 10); k = k + 1) begin
                if ((k % 10) == 9)
                    tick1;
                else
                    tick100;
            end
        end
    endtask

    task advance_tenths;
        input integer n;
        integer k;
        begin
            for (k = 0; k < n; k = k + 1)
                tick100;
        end
    endtask

    task start_round;
        begin
            keygen_press;
            wait_state(S_SHOW_TARGET);
            advance_seconds(3);
            wait_state(S_PLAYING);
        end
    endtask

    task finish_round_fast;
        begin
            player_lag = rng_angle;
            advance_tenths(5);
            confirm_press;
            wait_state(S_ROUND_RESULT);
            advance_seconds(3);
        end
    endtask

    initial begin
        $display("=== Teste game_fsm ===");
        clk = 1'b0;
        rst = 1'b1;
        key_gen = 1'b0;
        key_confirm = 1'b0;
        sw_restart = 1'b0;
        tick_100ms = 1'b0;
        tick_1s = 1'b0;
        player_lag = 8'd90;
        rng_angle = 8'd42;

        repeat (4) @(posedge clk);
        #1;
        rst = 1'b0;
        repeat (2) @(posedge clk);
        #1;

        check(state === S_IDLE, "reset -> IDLE");
        check(round === 2'd1, "reset -> rodada 1");
        check(total === 16'd0, "reset -> total 0");

        // ---------- Rodada 1: confirmacao rapida + tempos exatos ----------
        // Ticks avulsos em IDLE (fase arbitraria) nao podem encurtar o
        // SHOW_TARGET: o contador de decimos zera na entrada do estado (P6).
        advance_tenths(7);
        tick1;
        check(state === S_IDLE, "ticks avulsos em IDLE nao mudam o estado");
        keygen_press;
        check(tick_resync === 1'b1, "entrada de SHOW_TARGET pede resync (fase exata)");
        wait_state(S_SHOW_TARGET);
        advance_tenths(29);
        check(state === S_SHOW_TARGET, "SHOW_TARGET: 29 ticks (2,9 s) ainda nao sai");
        tick100; // 30o tick = 3,0 s apos a entrada
        wait_state(S_PLAYING);
        check(state === S_PLAYING, "rodada 1 -> PLAYING apos exatos 30 ticks");
        check(target === 8'd42, "alvo sorteado = 42");
        check(time_ds === 8'd0, "PLAYING inicia em t_ds=0");

        player_lag = 8'd42;
        advance_tenths(5); // 0.5 s
        confirm_press;
        wait_state(S_ROUND_RESULT);
        check(round_score === 16'd1000, "confirmacao rapida e exata -> 1000");
        check(timeout === 1'b0, "confirmacao normal nao marca timeout");

        // ROUND_RESULT tambem dura exatos 30 ticks de 100 ms (3,0 s).
        advance_tenths(29);
        check(state === S_ROUND_RESULT, "ROUND_RESULT: 29 ticks (2,9 s) ainda nao sai");
        tick100; // 30o tick = 3,0 s apos a entrada
        wait_state(S_SHOW_TARGET);
        check(round === 2'd2, "apos rodada 1 -> rodada 2");

        // ---------- Rodada 2: timeout ----------
        advance_seconds(3);
        wait_state(S_PLAYING);
        player_lag = 8'd42;
        advance_tenths(100); // 10 s
        wait_state(S_ROUND_RESULT);
        check(timeout === 1'b1, "timeout de 10 s detectado");
        check(round_score === 16'd850, "timeout usa fator de tempo zero -> 850");

        advance_seconds(3);
        wait_state(S_SHOW_TARGET);
        check(round === 2'd3, "apos rodada 2 -> rodada 3");

        // ---------- Rodada 3: reinicio no meio ----------
        advance_seconds(3);
        wait_state(S_PLAYING);
        advance_tenths(10);
        restart_press;
        wait_state(S_IDLE);
        check(state === S_IDLE, "SW0 reinicia no meio da rodada");
        check(round === 2'd1, "reinicio -> rodada 1");
        check(total === 16'd0, "reinicio -> total 0");
        check(timeout === 1'b0, "reinicio limpa timeout");

        // ---------- Partida completa de 3 rodadas ----------
        rng_angle = 8'd77;
        start_round;
        check(round === 2'd1, "nova partida comeca na rodada 1");
        check(target === 8'd77, "novo alvo = 77");
        finish_round_fast;
        check(round_score === 16'd1000, "partida nova: rodada 1 = 1000");
        wait_state(S_SHOW_TARGET);
        check(round === 2'd2, "partida nova: rodada 2");

        advance_seconds(3);
        wait_state(S_PLAYING);
        finish_round_fast;
        check(round_score === 16'd1000, "partida nova: rodada 2 = 1000");
        wait_state(S_SHOW_TARGET);
        check(round === 2'd3, "partida nova: rodada 3");

        advance_seconds(3);
        wait_state(S_PLAYING);
        finish_round_fast;
        check(round_score === 16'd1000, "partida nova: rodada 3 = 1000");
        wait_state(S_FINAL);
        check(total === 16'd1000, "FINAL: media = 1000");
        check(state === S_FINAL, "3 rodadas -> FINAL");

        // ---------- Partida seguida de outra ----------
        keygen_press;
        wait_state(S_SHOW_TARGET);
        check(round === 2'd1, "KEY1 em FINAL inicia nova partida na rodada 1");
        check(total === 16'd0, "nova partida zera total");

        if (errors == 0)
            $display("=== TODOS OS TESTES PASSARAM ===");
        else
            $display("=== %0d TESTE(S) FALHARAM ===", errors);

        $finish;
    end

endmodule
