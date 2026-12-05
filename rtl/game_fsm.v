// game_fsm.v
// FSM do jogo ANGLE GAME.
//
// Fluxo:
//   IDLE --KEY[1]--> WAIT_GEN --(1 ciclo)--> SHOW_TARGET (3 s)
//        --> PLAYING (10 s, timeout automatico) --KEY[0]/timeout--> ROUND_RESULT (3 s)
//        --> WAIT_GEN (proxima rodada) ou FINAL (apos 3 rodadas)
//   FINAL --KEY[1]--> WAIT_GEN (nova partida)
//   SW[0] (qualquer transicao) reinicia em qualquer estado.
//
// O angulo usado na confirmacao e player_lag no instante do clique.
// No timeout, trava o angulo atual com time_ds=100 (fator de tempo zero).
// A pontuacao e calculada por score_calc em pipeline (start/done).
// SHOW_TARGET e ROUND_RESULT duram exatamente 3,0 s: um contador de
// decimos (tick_100ms) e' zerado na entrada do estado e a transicao sai
// no 30o tick — sem depender da fase do tick_1s livre. tick_resync pede
// ao clk_tick_gen que zere a fase do divisor de 100 ms na entrada de
// SHOW_TARGET/PLAYING/ROUND_RESULT, para o 1o tick sair 100 ms apos a
// entrada (em PLAYING, t_ds comeca em 0 de forma exata).
//
// Estado (3 bits): IDLE=0, WAIT_GEN=1, SHOW_TARGET=2, PLAYING=3,
//                  ROUND_RESULT=4, FINAL=5.
// Verilog-2001.

module game_fsm #(
    parameter integer N_ROUNDS       = 3,
    parameter integer SHOW_TARGET_S  = 3,
    parameter integer ROUND_RESULT_S = 3,
    parameter integer PLAY_TIMEOUT_DS = 100
)(
    input  wire        clk,
    input  wire        rst,
    input  wire        key_gen,        // pulso ao pressionar KEY[1]
    input  wire        key_confirm,    // pulso ao pressionar KEY[0]
    input  wire        sw_restart,     // qualquer transicao de SW[0]
    input  wire        tick_100ms,
    input  wire        tick_1s,
    input  wire [7:0]  player_lag,     // angulo defasado no instante do clique
    input  wire [7:0]  rng_angle,      // alvo sorteado pelo lfsr_rng
    output reg  [2:0]  state,
    output reg  [1:0]  round,          // 1..3
    output reg  [7:0]  target,         // 0..180
    output reg  [7:0]  time_ds,        // 0..100
    output reg  [15:0] round_score,    // 0..1000
    output reg  [15:0] total,          // 0..1000 (media final)
    output reg         timeout,        // 1 = ultima rodada terminou por timeout
    output wire        tick_resync     // 1 = zerar a fase do divisor de ticks
);

    localparam [2:0] S_IDLE         = 3'd0;
    localparam [2:0] S_WAIT_GEN     = 3'd1;
    localparam [2:0] S_SHOW_TARGET  = 3'd2;
    localparam [2:0] S_PLAYING      = 3'd3;
    localparam [2:0] S_ROUND_RESULT = 3'd4;
    localparam [2:0] S_FINAL        = 3'd5;

    localparam [1:0] ROUND_FIRST = 2'd1;

    reg [2:0]  next_state;
    reg [7:0]  ds_cnt;          // decimos dentro de SHOW_TARGET/ROUND_RESULT
    reg [17:0] sum_scores;      // acumulador das rodadas (max 3000)

    // Limiares em decimos: SHOW_TARGET_S*10 ticks de 100 ms (= 30 = 3,0 s).
    localparam integer SHOW_DS = SHOW_TARGET_S * 10;
    localparam integer RESULT_DS = ROUND_RESULT_S * 10;

    // Pede ressincronizacao do divisor de ticks no edge de entrada dos
    // estados temporizados (WAIT_GEN->SHOW_TARGET, SHOW_TARGET->PLAYING,
    // PLAYING->ROUND_RESULT): nesse edge os contadores do clk_tick_gen
    // voltam a 0 junto com a FSM, logo o proximo tick_100ms sai 100 ms
    // depois da entrada no estado.
    assign tick_resync = (state == S_WAIT_GEN) ||
                         ((state == S_SHOW_TARGET) && (next_state == S_PLAYING)) ||
                         ((state == S_PLAYING) && (next_state == S_ROUND_RESULT));

    // Media = soma/3 exata por reciproco (21846/2^16), valida para 0..3000.
    wire [33:0] avg_prod = sum_scores * 34'd21846;
    wire [17:0] avg_val  = avg_prod[33:16];

    // ---------- Pontuacao (pipeline) ----------
    reg         scoring;
    reg         sc_start;
    reg  [7:0]  sc_player;
    reg  [7:0]  sc_time;
    wire [15:0] sc_score;
    wire        sc_done;

    score_calc u_score (
        .clk     (clk),
        .rst     (rst),
        .start   (sc_start),
        .target  (target),
        .player  (sc_player),
        .time_ds (sc_time),
        .score   (sc_score),
        .done    (sc_done)
    );

    // ---------- Bloco 1: registrador de estado ----------
    always @(posedge clk) begin
        if (rst || sw_restart)
            state <= S_IDLE;
        else
            state <= next_state;
    end

    // ---------- Bloco 2: proximo estado ----------
    always @(*) begin
        next_state = state;
        case (state)
            S_IDLE:
                if (key_gen)
                    next_state = S_WAIT_GEN;

            S_WAIT_GEN:
                next_state = S_SHOW_TARGET;

            S_SHOW_TARGET:
                if (tick_100ms && (ds_cnt == (SHOW_DS - 1)))
                    next_state = S_PLAYING;

            S_PLAYING: begin
                if (scoring) begin
                    if (sc_done)
                        next_state = S_ROUND_RESULT;
                end else if (key_confirm || (time_ds >= PLAY_TIMEOUT_DS)) begin
                    // Permanece em PLAYING durante o pipeline de pontuacao.
                    next_state = S_PLAYING;
                end
            end

            S_ROUND_RESULT:
                if (tick_100ms && (ds_cnt == (RESULT_DS - 1))) begin
                    if (round == N_ROUNDS)
                        next_state = S_FINAL;
                    else
                        next_state = S_WAIT_GEN;
                end

            S_FINAL:
                if (key_gen)
                    next_state = S_WAIT_GEN;

            default:
                next_state = S_IDLE;
        endcase

        if (sw_restart)
            next_state = S_IDLE;
    end

    // ---------- Bloco 3: saidas e datapath ----------
    always @(posedge clk) begin
        if (rst || sw_restart) begin
            round       <= ROUND_FIRST;
            target      <= 8'd0;
            time_ds     <= 8'd0;
            round_score <= 16'd0;
            total       <= 16'd0;
            timeout     <= 1'b0;
            ds_cnt      <= 8'd0;
            sum_scores  <= 18'd0;
            scoring     <= 1'b0;
            sc_start    <= 1'b0;
            sc_player   <= 8'd0;
            sc_time     <= 8'd0;
        end else begin
            sc_start <= 1'b0;

            // ds_cnt so conta em SHOW_TARGET/ROUND_RESULT (zerado fora deles,
            // logo zerado na entrada: o 1o tick apos a entrada conta 1)
            if ((state != S_SHOW_TARGET) && (state != S_ROUND_RESULT))
                ds_cnt <= 8'd0;

            case (state)
                S_IDLE: begin
                    time_ds <= 8'd0;
                    timeout <= 1'b0;
                end

                S_WAIT_GEN: begin
                    // Sorteio por rejeicao ja filtrado pelo lfsr_rng.
                    target      <= rng_angle;
                    time_ds     <= 8'd0;
                    round_score <= 16'd0;
                    timeout     <= 1'b0;
                    ds_cnt      <= 8'd0;
                end

                S_SHOW_TARGET: begin
                    time_ds <= 8'd0;
                    if (tick_100ms) begin
                        if (ds_cnt == (SHOW_DS - 1))
                            ds_cnt <= 8'd0;
                        else
                            ds_cnt <= ds_cnt + 1'b1;
                    end
                end

                S_PLAYING: begin
                    if (!scoring) begin
                        if (tick_100ms && (time_ds < PLAY_TIMEOUT_DS))
                            time_ds <= time_ds + 1'b1;

                        if (key_confirm || (time_ds >= PLAY_TIMEOUT_DS)) begin
                            scoring   <= 1'b1;
                            sc_start  <= 1'b1;
                            sc_player <= player_lag;
                            sc_time   <= time_ds;
                            timeout   <= (time_ds >= PLAY_TIMEOUT_DS);
                        end
                    end
                end

                S_ROUND_RESULT: begin
                    if (tick_100ms) begin
                        if (ds_cnt == (RESULT_DS - 1)) begin
                            ds_cnt <= 8'd0;
                            if (round == N_ROUNDS)
                                // media = soma/3 exata por reciproco (21846/2^16)
                                total <= avg_val[15:0];
                            else
                                round <= round + 1'b1;
                        end else begin
                            ds_cnt <= ds_cnt + 1'b1;
                        end
                    end
                end

                S_FINAL: begin
                    ds_cnt <= 8'd0;
                    if (key_gen) begin
                        round       <= ROUND_FIRST;
                        target      <= rng_angle;
                        time_ds     <= 8'd0;
                        round_score <= 16'd0;
                        total       <= 16'd0;
                        timeout     <= 1'b0;
                        sum_scores  <= 18'd0;
                        scoring     <= 1'b0;
                    end
                end

                default: begin
                    ds_cnt <= 8'd0;
                end
            endcase

            // Conclusao da pontuacao (comum a qualquer estado, mas so ativa
            // enquanto scoring=1, o que ocorre em PLAYING).
            if (scoring && sc_done) begin
                round_score <= sc_score;
                sum_scores  <= sum_scores + sc_score;
                scoring     <= 1'b0;
            end
        end
    end

endmodule
