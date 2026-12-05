// angles_game_top.v
// Top-level do jogo ANGLE GAME para DE10-Lite (MAX 10 10M50DAF484C7G).
//
// Controles:
//   KEY[1] = GERAR alvo (dispara ao pressionar, ativo-baixo invertido)
//   KEY[0] = CONFIRMAR (dispara ao pressionar)
//   SW[0]  = INICIAR/REINICIAR (qualquer transicao, em qualquer estado)
//   SW[2]  = angulo manual sobe   (autorepeat 40 ms/grau)
//   SW[3]  = angulo manual desce  (autorepeat 40 ms/grau)
//
// Com USE_SENSOR=0 o angulo do jogador vem das chaves SW[3:2], inicia em 90.
// A integracao com o sensor fica no ponto marcado "INTEGRACAO: ligar angle_calc aqui".
//
// Verilog-2001.

module angles_game_top #(
    parameter USE_SENSOR      = 0,          // 0 = angulo manual (SW[3:2])
    parameter integer CLK_FREQ_HZ = 50000000
)(
    input  wire        MAX10_CLK1_50,
    input  wire [1:0]  KEY,
    input  wire [9:0]  SW,
    output wire [7:0]  HEX0, HEX1, HEX2, HEX3, HEX4, HEX5,
    output wire [9:0]  LEDR,
    output wire        GSENSOR_CS_N,
    output wire        GSENSOR_SCLK,
    inout  wire        GSENSOR_SDI,
    inout  wire        GSENSOR_SDO,
    input  wire [2:1]  GSENSOR_INT
);

    // ---------- Reset de power-on (sincrono interno) ----------
    // Registrador sem initial block: na FPGA inicia em 0 e conta ate saturar.
    reg [11:0] por_cnt = 12'd0;
    always @(posedge MAX10_CLK1_50)
        if (por_cnt != 12'hFFF)
            por_cnt <= por_cnt + 1'b1;
    wire rst = (por_cnt != 12'hFFF);

    // ---------- Estados (mesma codificacao de game_fsm) ----------
    localparam [2:0] S_IDLE         = 3'd0;
    localparam [2:0] S_WAIT_GEN     = 3'd1;
    localparam [2:0] S_SHOW_TARGET  = 3'd2;
    localparam [2:0] S_PLAYING      = 3'd3;
    localparam [2:0] S_ROUND_RESULT = 3'd4;
    localparam [2:0] S_FINAL        = 3'd5;

    // ---------- Codigos de caractere do seg7_decoder ----------
    localparam [4:0] CH_A     = 5'd10;
    localparam [4:0] CH_P     = 5'd11;
    localparam [4:0] CH_L     = 5'd12;
    localparam [4:0] CH_Y     = 5'd13;
    localparam [4:0] CH_r     = 5'd14;
    localparam [4:0] CH_S     = 5'd15;
    localparam [4:0] CH_c     = 5'd16;
    localparam [4:0] CH_DASH  = 5'd17;
    localparam [4:0] CH_BLANK = 5'd18;

    // ---------- Ticks ----------
    wire tick_1ms, tick_10ms, tick_100ms, tick_1s;
    clk_tick_gen #(.CLK_FREQ_HZ(CLK_FREQ_HZ)) u_clk_tick (
        .clk        (MAX10_CLK1_50),
        .rst        (rst),
        .tick_1ms   (tick_1ms),
        .tick_10ms  (tick_10ms),
        .tick_100ms (tick_100ms),
        .tick_1s    (tick_1s)
    );

    // ---------- Debounce/sincronizacao das entradas ----------
    // KEY e ativo-baixo: inverter antes para disparar ao PRESSIONAR.
    wire key0_press, key1_press;
    sync_debounce_edge #(.DEBOUNCE_MS(20), .CLK_FREQ_HZ(CLK_FREQ_HZ)) u_db_key0 (
        .clk         (MAX10_CLK1_50),
        .rst         (rst),
        .async_in    (~KEY[0]),
        .sync_out    (),
        .rising_edge (key0_press),
        .falling_edge(),
        .any_edge    ()
    );

    sync_debounce_edge #(.DEBOUNCE_MS(20), .CLK_FREQ_HZ(CLK_FREQ_HZ)) u_db_key1 (
        .clk         (MAX10_CLK1_50),
        .rst         (rst),
        .async_in    (~KEY[1]),
        .sync_out    (),
        .rising_edge (key1_press),
        .falling_edge(),
        .any_edge    ()
    );

    wire sw0_edge;
    sync_debounce_edge #(.DEBOUNCE_MS(20), .CLK_FREQ_HZ(CLK_FREQ_HZ)) u_db_sw0 (
        .clk         (MAX10_CLK1_50),
        .rst         (rst),
        .async_in    (SW[0]),
        .sync_out    (),
        .rising_edge (),
        .falling_edge(),
        .any_edge    (sw0_edge)
    );

    wire sw2_lvl, sw3_lvl;
    sync_debounce_edge #(.DEBOUNCE_MS(20), .CLK_FREQ_HZ(CLK_FREQ_HZ)) u_db_sw2 (
        .clk         (MAX10_CLK1_50),
        .rst         (rst),
        .async_in    (SW[2]),
        .sync_out    (sw2_lvl),
        .rising_edge (),
        .falling_edge(),
        .any_edge    ()
    );

    sync_debounce_edge #(.DEBOUNCE_MS(20), .CLK_FREQ_HZ(CLK_FREQ_HZ)) u_db_sw3 (
        .clk         (MAX10_CLK1_50),
        .rst         (rst),
        .async_in    (SW[3]),
        .sync_out    (sw3_lvl),
        .rising_edge (),
        .falling_edge(),
        .any_edge    ()
    );

    // ---------- Angulo manual (SW[3:2], autorepeat 40 ms) ----------
    localparam [7:0] ANGLE_MIN  = 8'd0;
    localparam [7:0] ANGLE_MAX  = 8'd180;
    localparam [7:0] ANGLE_INIT = 8'd90;

    reg [7:0] manual_angle;
    reg [1:0] repeat_cnt;

    always @(posedge MAX10_CLK1_50) begin
        if (rst || sw0_edge) begin
            manual_angle <= ANGLE_INIT;
            repeat_cnt   <= 2'd0;
        end else if (tick_10ms) begin
            if (sw2_lvl && !sw3_lvl) begin
                if (repeat_cnt == 2'd3) begin
                    repeat_cnt <= 2'd0;
                    if (manual_angle < ANGLE_MAX)
                        manual_angle <= manual_angle + 1'b1;
                end else begin
                    repeat_cnt <= repeat_cnt + 1'b1;
                end
            end else if (sw3_lvl && !sw2_lvl) begin
                if (repeat_cnt == 2'd3) begin
                    repeat_cnt <= 2'd0;
                    if (manual_angle > ANGLE_MIN)
                        manual_angle <= manual_angle - 1'b1;
                end else begin
                    repeat_cnt <= repeat_cnt + 1'b1;
                end
            end else begin
                repeat_cnt <= 2'd0;
            end
        end
    end

    // ---------- Interface do jogador ----------
    wire [7:0] player_live;
    wire [7:0] player_lag;
    wire       player_valid;

    // INTEGRACAO: ligar angle_calc aqui (branch do agente SENSOR).
    // Enquanto o sensor nao esta integrado, USE_SENSOR=0 usa o angulo manual.
    assign player_live  = manual_angle;
    assign player_lag   = manual_angle;
    assign player_valid = 1'b1;

    // ---------- Sorteio de alvo ----------
    wire [7:0] rng_angle;
    lfsr_rng u_rng (
        .clk   (MAX10_CLK1_50),
        .rst   (rst),
        .angle (rng_angle)
    );

    // ---------- FSM ----------
    wire [2:0]  state;
    wire [1:0]  round;
    wire [7:0]  target_angle;
    wire [7:0]  time_ds;
    wire [15:0] round_score;
    wire [15:0] total_score;
    wire        timeout;

    game_fsm u_game (
        .clk          (MAX10_CLK1_50),
        .rst          (rst),
        .key_gen      (key1_press),
        .key_confirm  (key0_press),
        .sw_restart   (sw0_edge),
        .tick_100ms   (tick_100ms),
        .tick_1s      (tick_1s),
        .player_lag   (player_lag),
        .rng_angle    (rng_angle),
        .state        (state),
        .round        (round),
        .target       (target_angle),
        .time_ds      (time_ds),
        .round_score  (round_score),
        .total        (total_score),
        .timeout      (timeout)
    );

    // ---------- Binario -> BCD ----------
    wire [11:0] target_bcd;
    wire [11:0] live_bcd;
    wire [15:0] score_bcd;
    wire [15:0] total_bcd;

    bin2bcd #(.WIDTH(8),  .DIGITS(3)) u_bcd_target (
        .bin (target_angle),
        .bcd (target_bcd)
    );

    bin2bcd #(.WIDTH(8),  .DIGITS(3)) u_bcd_live (
        .bin (player_live),
        .bcd (live_bcd)
    );

    bin2bcd #(.WIDTH(16), .DIGITS(4)) u_bcd_score (
        .bin (round_score),
        .bcd (score_bcd)
    );

    bin2bcd #(.WIDTH(16), .DIGITS(4)) u_bcd_total (
        .bin (total_score),
        .bcd (total_bcd)
    );

    wire [3:0] tgt_h = target_bcd[11:8];
    wire [3:0] tgt_t = target_bcd[7:4];
    wire [3:0] tgt_o = target_bcd[3:0];

    wire [3:0] liv_h = live_bcd[11:8];
    wire [3:0] liv_t = live_bcd[7:4];
    wire [3:0] liv_o = live_bcd[3:0];

    wire [3:0] sc_th = score_bcd[15:12];
    wire [3:0] sc_hu = score_bcd[11:8];
    wire [3:0] sc_te = score_bcd[7:4];
    wire [3:0] sc_on = score_bcd[3:0];

    wire [3:0] to_th = total_bcd[15:12];
    wire [3:0] to_hu = total_bcd[11:8];
    wire [3:0] to_te = total_bcd[7:4];
    wire [3:0] to_on = total_bcd[3:0];

    // Alternancia de 1 s no ROUND_RESULT (angulos <-> pontuacao)
    reg result_alt;
    always @(posedge MAX10_CLK1_50) begin
        if (rst || sw0_edge)
            result_alt <= 1'b0;
        else if (state == S_ROUND_RESULT) begin
            if (tick_1s)
                result_alt <= ~result_alt;
        end else begin
            result_alt <= 1'b0;
        end
    end

    // ---------- Layout do display ----------
    reg [4:0] ch0, ch1, ch2, ch3, ch4, ch5;

    always @(*) begin
        ch0 = CH_BLANK;
        ch1 = CH_BLANK;
        ch2 = CH_BLANK;
        ch3 = CH_BLANK;
        ch4 = CH_BLANK;
        ch5 = CH_BLANK;

        case (state)
            S_IDLE: begin
                ch3 = CH_P;
                ch2 = CH_L;
                ch1 = CH_A;
                ch0 = CH_Y;
            end

            S_WAIT_GEN: begin
                ch5 = CH_r;
                ch4 = {3'b000, round};
                ch3 = CH_DASH;
                ch2 = CH_DASH;
                ch1 = CH_DASH;
                ch0 = CH_DASH;
            end

            S_SHOW_TARGET: begin
                ch2 = {1'b0, tgt_h};
                ch1 = {1'b0, tgt_t};
                ch0 = {1'b0, tgt_o};
            end

            S_PLAYING: begin
                ch5 = {1'b0, tgt_h};
                ch4 = {1'b0, tgt_t};
                ch3 = {1'b0, tgt_o};
                ch2 = {1'b0, liv_h};
                ch1 = {1'b0, liv_t};
                ch0 = {1'b0, liv_o};
            end

            S_ROUND_RESULT: begin
                if (result_alt) begin
                    // Pontuacao da rodada em HEX3..0, com supressao de zeros.
                    if (sc_th != 4'd0) begin
                        ch3 = {1'b0, sc_th};
                        ch2 = {1'b0, sc_hu};
                        ch1 = {1'b0, sc_te};
                        ch0 = {1'b0, sc_on};
                    end else if (sc_hu != 4'd0) begin
                        ch2 = {1'b0, sc_hu};
                        ch1 = {1'b0, sc_te};
                        ch0 = {1'b0, sc_on};
                    end else if (sc_te != 4'd0) begin
                        ch1 = {1'b0, sc_te};
                        ch0 = {1'b0, sc_on};
                    end else begin
                        ch0 = {1'b0, sc_on};
                    end
                end else begin
                    ch5 = {1'b0, tgt_h};
                    ch4 = {1'b0, tgt_t};
                    ch3 = {1'b0, tgt_o};
                    ch2 = {1'b0, liv_h};
                    ch1 = {1'b0, liv_t};
                    ch0 = {1'b0, liv_o};
                end
            end

            S_FINAL: begin
                ch5 = CH_S;
                ch4 = CH_c;
                // Total em HEX3..0, com supressao de zeros.
                if (to_th != 4'd0) begin
                    ch3 = {1'b0, to_th};
                    ch2 = {1'b0, to_hu};
                    ch1 = {1'b0, to_te};
                    ch0 = {1'b0, to_on};
                end else if (to_hu != 4'd0) begin
                    ch2 = {1'b0, to_hu};
                    ch1 = {1'b0, to_te};
                    ch0 = {1'b0, to_on};
                end else if (to_te != 4'd0) begin
                    ch1 = {1'b0, to_te};
                    ch0 = {1'b0, to_on};
                end else begin
                    ch0 = {1'b0, to_on};
                end
            end

            default: begin
                ch0 = CH_BLANK;
                ch1 = CH_BLANK;
                ch2 = CH_BLANK;
                ch3 = CH_BLANK;
                ch4 = CH_BLANK;
                ch5 = CH_BLANK;
            end
        endcase
    end

    // ---------- Decoders 7-seg (ativo baixo) ----------
    seg7_decoder u_dec0 (.char_code(ch0), .dp_on(1'b0), .seg(HEX0));
    seg7_decoder u_dec1 (.char_code(ch1), .dp_on(1'b0), .seg(HEX1));
    seg7_decoder u_dec2 (.char_code(ch2), .dp_on(1'b0), .seg(HEX2));
    seg7_decoder u_dec3 (.char_code(ch3), .dp_on(1'b0), .seg(HEX3));
    seg7_decoder u_dec4 (.char_code(ch4), .dp_on(1'b0), .seg(HEX4));
    seg7_decoder u_dec5 (.char_code(ch5), .dp_on(1'b0), .seg(HEX5));

    // ---------- LEDs ----------
    wire [7:0]  time_s_w    = time_ds / 8'd10;         // 0..10
    wire [15:0] final_bar_w = total_score / 16'd100;   // 0..10
    wire [3:0]  time_s      = time_s_w[3:0];
    wire [3:0]  final_bar   = final_bar_w[3:0];
    reg  [9:0] ledr_r;

    always @(*) begin
        ledr_r = 10'd0;
        case (state)
            S_PLAYING: ledr_r = 10'h3FF << time_s;
            S_FINAL:   ledr_r = (10'h001 << final_bar) - 1'b1;
            default:   ledr_r = 10'd0;
        endcase
    end

    assign LEDR = ledr_r;

    // ---------- GSENSOR (inativo enquanto sensor nao integrado) ----------
    assign GSENSOR_CS_N  = 1'b1;
    assign GSENSOR_SCLK  = 1'b1;
    assign GSENSOR_SDI   = 1'bz;
    assign GSENSOR_SDO   = 1'bz;
    // GSENSOR_INT nao usado com USE_SENSOR=0.

endmodule
