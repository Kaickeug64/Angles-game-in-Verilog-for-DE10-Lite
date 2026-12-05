// angles_game_top.v
// Top-level do jogo ANGLE GAME para DE10-Lite (MAX 10 10M50DAF484C6GES).
// Integra: debounce, clock ticks, LFSR RNG, score_calc, bin2bcd, seg7_decoder.
//
// Fluxo do jogo:
//   IDLE   -> pressiona KEY[0]: sorteia angulo-alvo e inicia rodada
//   PLAY   -> SW[0] incrementa / SW[1] decrementa angulo do jogador (0..180)
//             pressiona KEY[0]: confirma e calcula pontuacao
//   RESULT -> pressiona KEY[0]: volta para IDLE (nova rodada)
//
// Displays:
//   HEX0..HEX2 = pontuacao (3 digitos, 0..999; score 1000 aparece como 000)
//   HEX3..HEX5 = angulo-alvo (3 digitos, 0..180)
//   LEDR[2:0]  = estado atual
// Verilog-2001.

module angles_game_top (
    input  wire        MAX10_CLK1_50,     // 50 MHz (renomeado: era MAX10_CLK1_50)
    input  wire [1:0]  KEY,               // KEY[0]=start/confirmar, KEY[1]=reset (ativo baixo)
    input  wire [9:0]  SW,                // SW[0]=incrementa, SW[1]=decrementa
    output wire [7:0]  HEX0, HEX1, HEX2, HEX3, HEX4, HEX5, // 7 seg + dp
    output wire [9:0]  LEDR,              // LEDs indicadores de estado
    output wire        GSENSOR_CS_N,      // CS_N = 1 (inativo)
    output wire        GSENSOR_SCLK,      // SCLK = 1 (inativo)
    inout  wire        GSENSOR_SDI,       // SDI (alta impedancia)
    inout  wire        GSENSOR_SDO,       // SDO (alta impedancia)
    input  wire [2:1]  GSENSOR_INT        // interrupcoes do sensor (entrada)
);

    // Reset ativo alto sincrono (KEY[1] ativo baixo na placa)
    wire rst = ~KEY[1];

    // ---------- Gerador de ticks ----------
    wire tick_1ms, tick_10ms, tick_1s;
    clk_tick_gen u_clk_tick (
        .clk       (MAX10_CLK1_50),
        .rst       (rst),
        .tick_1ms  (tick_1ms),
        .tick_10ms (tick_10ms),
        .tick_1s   (tick_1s)
    );

    // ---------- Debounce das entradas ----------
    wire key0_rise;
    sync_debounce_edge u_db_key0 (
        .clk          (MAX10_CLK1_50),
        .rst          (rst),
        .async_in     (KEY[0]),
        .sync_out     (),
        .rising_edge  (key0_rise),
        .falling_edge ()
    );

    wire sw0_rise;
    sync_debounce_edge u_db_sw0 (
        .clk          (MAX10_CLK1_50),
        .rst          (rst),
        .async_in     (SW[0]),
        .sync_out     (),
        .rising_edge  (sw0_rise),
        .falling_edge ()
    );

    wire sw1_rise;
    sync_debounce_edge u_db_sw1 (
        .clk          (MAX10_CLK1_50),
        .rst          (rst),
        .async_in     (SW[1]),
        .sync_out     (),
        .rising_edge  (sw1_rise),
        .falling_edge ()
    );

    // ---------- LFSR RNG (angulo 0..180 continuamente) ----------
    wire [7:0] rng_angle;
    lfsr_rng u_rng (
        .clk   (MAX10_CLK1_50),
        .rst   (rst),
        .angle (rng_angle)
    );

    // ---------- FSM ----------
    localparam S_IDLE   = 2'd0;
    localparam S_PLAY   = 2'd1;
    localparam S_RESULT = 2'd2;

    reg [1:0]  state;
    reg [7:0]  target_angle;
    reg [7:0]  player_angle;
    reg [15:0] score;
    reg [3:0]  time_used;   // 0..10 s
    reg [6:0]  timer_cnt;   // 0..99 (2 digitos BCD de 10 ms)

    // Calculo combinacional da pontuacao
    wire [15:0] score_calc_w;
    score_calc u_score (
        .target    (target_angle),
        .player    (player_angle),
        .time_used (time_used),
        .score     (score_calc_w)
    );

    always @(posedge MAX10_CLK1_50) begin
        if (rst) begin
            state        <= S_IDLE;
            target_angle <= 8'd0;
            player_angle <= 8'd0;
            score        <= 16'd0;
            time_used    <= 4'd0;
            timer_cnt    <= 7'd0;
        end else begin
            case (state)
                S_IDLE: begin
                    player_angle <= 8'd90;
                    time_used    <= 4'd0;
                    timer_cnt    <= 7'd0;
                    if (key0_rise) begin
                        target_angle <= rng_angle;  // trava alvo
                        state        <= S_PLAY;
                    end
                end

                S_PLAY: begin
                    if (sw0_rise && player_angle < 8'd180)
                        player_angle <= player_angle + 1'b1;
                    if (sw1_rise && player_angle > 8'd0)
                        player_angle <= player_angle - 1'b1;

                    // Contador de tempo: 100 ticks de 10 ms = 1 s (max 10 s)
                    if (tick_10ms) begin
                        if (timer_cnt == 7'd99) begin
                            timer_cnt <= 7'd0;
                            if (time_used < 4'd10)
                                time_used <= time_used + 1'b1;
                        end else begin
                            timer_cnt <= timer_cnt + 1'b1;
                        end
                    end

                    if (key0_rise) begin
                        score <= score_calc_w;   // trava pontuacao
                        state <= S_RESULT;
                    end
                end

                S_RESULT: begin
                    if (key0_rise)
                        state <= S_IDLE;
                end

                default: state <= S_IDLE;
            endcase
        end
    end

    // ---------- Binario -> BCD ----------
    wire [11:0] target_bcd;  // 3 digitos (0..180)
    wire [11:0] score_bcd;   // 3 digitos (0..999)

    bin2bcd #(.WIDTH(8),  .DIGITS(3)) u_bcd_target (
        .bin (target_angle),
        .bcd (target_bcd)
    );
    bin2bcd #(.WIDTH(16), .DIGITS(3)) u_bcd_score (
        .bin (score),
        .bcd (score_bcd)
    );

    // ---------- Codigos de caractere ----------
    wire [4:0] ch_score_u = score_bcd[3:0];
    wire [4:0] ch_score_d = score_bcd[7:4];
    wire [4:0] ch_score_c = score_bcd[11:8];

    wire [4:0] ch_tgt_u = target_bcd[3:0];
    wire [4:0] ch_tgt_d = target_bcd[7:4];
    wire [4:0] ch_tgt_c = target_bcd[11:8];

    // ---------- Decoders 7-seg ----------
    seg7_decoder u_dec_score_u (.char_code(ch_score_u), .dp_on(1'b0), .seg(HEX0));
    seg7_decoder u_dec_score_d (.char_code(ch_score_d), .dp_on(1'b0), .seg(HEX1));
    seg7_decoder u_dec_score_c (.char_code(ch_score_c), .dp_on(1'b0), .seg(HEX2));
    seg7_decoder u_dec_tgt_u   (.char_code(ch_tgt_u),   .dp_on(1'b0), .seg(HEX3));
    seg7_decoder u_dec_tgt_d   (.char_code(ch_tgt_d),   .dp_on(1'b0), .seg(HEX4));
    seg7_decoder u_dec_tgt_c   (.char_code(ch_tgt_c),   .dp_on(1'b0), .seg(HEX5));

    // ---------- LEDs ----------
    assign LEDR[1:0] = state;
    assign LEDR[2]   = (state == S_PLAY);
    assign LEDR[3]   = (state == S_RESULT);
    assign LEDR[9:4] = 6'd0;

    // GSENSOR (ADXL345 SPI, inativo)
    // CS_N = output -> 1 (inativo)
    // SCLK = output -> 1 (inativo)
    // SDI / SDO em alta impedância (no drive)
    // INT[2:1] = input (unused now)

endmodule