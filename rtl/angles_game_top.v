// angles_game_top.v
// Top-level do jogo ANGLE GAME para DE10-Lite (MAX 10 10M50DAF484C7G).
//
// Controles:
//   KEY[1] = GERAR alvo (dispara ao pressionar, ativo-baixo invertido)
//   KEY[0] = CONFIRMAR (dispara ao pressionar)
//   SW[0]  = INICIAR/REINICIAR (qualquer transicao, em qualquer estado)
//   SW[2]  = angulo manual sobe   (autorepeat 40 ms/grau, so USE_SENSOR=0)
//   SW[3]  = angulo manual desce  (autorepeat 40 ms/grau, so USE_SENSOR=0)
//   SW[8:7]= par de eixos do sensor (00=XY 01=XZ 10=YZ)
//   SW[5]  = sw_rot90 (usa (b,-a) no lugar de (a,b): desloca 90 graus)
//   SW[6]  = sw_flip  (angulo vira 180-theta)
//   SW[9]  = modo calibracao (displays: angulo ao vivo + par selecionado)
//
// USE_SENSOR=1 (revisao principal): angulo vem de adxl345_ctrl+angle_calc.
// USE_SENSOR=0 (revisao game_manual): angulo manual SW[3:2], inicia em 90,
//   e os pinos GSENSOR_* ficam inativos (CS_N=1, SCLK=1, SDI/SDO em Z).
// SPI_3WIRE=1: SDI bidirecional (SDIO). SPI_3WIRE=0: SDI=MOSI, SDO=MISO.
// Com player_valid=0 (sem gravidade suficiente no plano) os displays de
// angulo mostram tracos e o jogo usa o ultimo valor valido (angle_calc ja
// mantem angle_live/angle_lag nesse caso).
//
// Verilog-2001.

module angles_game_top #(
    // 1 = sensor; 0 = angulo manual (SW[3:2]). A revisao game_manual usa
    // a macro NO_SENSOR (VERILOG_MACRO), mesmo mecanismo de SPI_4WIRE:
    // set_parameter nao se aplicou a este parametro no Quartus 25.1.
`ifdef NO_SENSOR
    parameter USE_SENSOR      = 0,
`else
    parameter USE_SENSOR      = 1,
`endif
`ifdef SPI_4WIRE
    parameter SPI_3WIRE       = 0,
`else
    parameter SPI_3WIRE       = 1,
`endif
    parameter integer CLK_FREQ_HZ = 50000000,
    // Temporizacao do sensor em ciclos de clk (padrao = hardware; a TB de
    // sistema reduz so para acelerar a simulacao, como CLK_FREQ_HZ).
    parameter integer SENSOR_POR_CYCLES     = 500000,
    parameter integer SENSOR_POLL_CYCLES    = 500000,
    parameter integer SENSOR_RETRY_CYCLES   = 5000000,
    parameter integer SENSOR_TIMEOUT_CYCLES = 100000,
    parameter integer SENSOR_WARMUP_CYCLES  = 600000,
    parameter integer SPI_HALF_CYCLES       = 13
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
    localparam [4:0] CH_X     = 5'd20;
    localparam [4:0] CH_Z     = 5'd21;

    // ---------- Ticks ----------
    // tick_resync (da FSM) zera a fase dos divisores na entrada de
    // SHOW_TARGET/PLAYING/ROUND_RESULT: 30 ticks de 100 ms a partir da
    // entrada = exatamente 3,0 s, e t_ds comeca em 0 exato em PLAYING.
    wire tick_1ms, tick_10ms, tick_100ms, tick_1s;
    wire tick_resync;
    clk_tick_gen #(.CLK_FREQ_HZ(CLK_FREQ_HZ)) u_clk_tick (
        .clk        (MAX10_CLK1_50),
        .rst        (rst),
        .resync     (tick_resync),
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

    // ---------- Chaves do sensor (SW[9:5], nivel apos debounce 20 ms) ----------
    wire sw9_cal, sw8_lvl, sw7_lvl, sw6_flip, sw5_rot90;
    sync_debounce_edge #(.DEBOUNCE_MS(20), .CLK_FREQ_HZ(CLK_FREQ_HZ)) u_db_sw9 (
        .clk(MAX10_CLK1_50), .rst(rst), .async_in(SW[9]), .sync_out(sw9_cal),
        .rising_edge(), .falling_edge(), .any_edge()
    );
    sync_debounce_edge #(.DEBOUNCE_MS(20), .CLK_FREQ_HZ(CLK_FREQ_HZ)) u_db_sw8 (
        .clk(MAX10_CLK1_50), .rst(rst), .async_in(SW[8]), .sync_out(sw8_lvl),
        .rising_edge(), .falling_edge(), .any_edge()
    );
    sync_debounce_edge #(.DEBOUNCE_MS(20), .CLK_FREQ_HZ(CLK_FREQ_HZ)) u_db_sw7 (
        .clk(MAX10_CLK1_50), .rst(rst), .async_in(SW[7]), .sync_out(sw7_lvl),
        .rising_edge(), .falling_edge(), .any_edge()
    );
    sync_debounce_edge #(.DEBOUNCE_MS(20), .CLK_FREQ_HZ(CLK_FREQ_HZ)) u_db_sw6 (
        .clk(MAX10_CLK1_50), .rst(rst), .async_in(SW[6]), .sync_out(sw6_flip),
        .rising_edge(), .falling_edge(), .any_edge()
    );
    sync_debounce_edge #(.DEBOUNCE_MS(20), .CLK_FREQ_HZ(CLK_FREQ_HZ)) u_db_sw5 (
        .clk(MAX10_CLK1_50), .rst(rst), .async_in(SW[5]), .sync_out(sw5_rot90),
        .rising_edge(), .falling_edge(), .any_edge()
    );
    wire [1:0] axis_sel = {sw8_lvl, sw7_lvl};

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

    // Status do sensor (so com USE_SENSOR=1; usados pela TB de bancada/sistema)
    wire        sens_init_done;
    wire        sens_devid_ok;
    wire        sens_error;
    wire [7:0]  sens_devid;

    generate
        if (USE_SENSOR != 0) begin : g_sensor
            wire signed [15:0] sens_ax, sens_ay, sens_az;
            wire               sens_sample_valid;
            wire               spi_cs_n, spi_sclk, spi_sdi_val, spi_sdi_oe;
            wire [7:0]         sens_live, sens_lag;
            wire               sens_valid, sens_update;

            adxl345_ctrl #(
                .SPI_3WIRE(SPI_3WIRE),
                .POR_CYCLES(SENSOR_POR_CYCLES),
                .POLL_CYCLES(SENSOR_POLL_CYCLES),
                .RETRY_CYCLES(SENSOR_RETRY_CYCLES),
                .TIMEOUT_CYCLES(SENSOR_TIMEOUT_CYCLES),
                .WARMUP_CYCLES(SENSOR_WARMUP_CYCLES),
                .SPI_HALF_CYCLES(SPI_HALF_CYCLES)
            ) u_sensor (
                .clk(MAX10_CLK1_50), .rst(rst), .devid_byte(sens_devid),
                .ax(sens_ax), .ay(sens_ay), .az(sens_az),
                .sample_valid(sens_sample_valid),
                .init_done(sens_init_done), .devid_ok(sens_devid_ok),
                .sensor_error(sens_error),
                .spi_cs_n(spi_cs_n), .spi_sclk(spi_sclk),
                .spi_sdi_val(spi_sdi_val), .spi_sdi_oe(spi_sdi_oe),
                .spi_sdo_in(GSENSOR_SDO), .spi_sdio_in(GSENSOR_SDI)
            );

            angle_calc u_angle (
                .clk(MAX10_CLK1_50), .rst(rst),
                .ax(sens_ax), .ay(sens_ay), .az(sens_az),
                .sample_valid(sens_sample_valid),
                .axis_sel(axis_sel), .sw_rot90(sw5_rot90), .sw_flip(sw6_flip),
                .angle_live(sens_live), .angle_lag(sens_lag),
                .angle_valid(sens_valid), .angle_update(sens_update)
            );

            // angle_calc mantem o ultimo valor valido quando angle_valid=0,
            // logo player_live/player_lag ja sao o "ultimo valido" do jogo.
            assign player_live  = sens_live;
            assign player_lag   = sens_lag;
            assign player_valid = sens_valid;

            assign GSENSOR_CS_N = spi_cs_n;
            assign GSENSOR_SCLK = spi_sclk;
            assign GSENSOR_SDI  = spi_sdi_oe ? spi_sdi_val : 1'bz;
            assign GSENSOR_SDO  = 1'bz;
        end else begin : g_manual
            assign sens_init_done = 1'b0;
            assign sens_devid_ok  = 1'b0;
            assign sens_error     = 1'b0;
            assign sens_devid     = 8'd0;
            assign player_live    = manual_angle;
            assign player_lag     = manual_angle;
            assign player_valid   = 1'b1;
            assign GSENSOR_CS_N   = 1'b1;
            assign GSENSOR_SCLK   = 1'b1;
            assign GSENSOR_SDI    = 1'bz;
            assign GSENSOR_SDO    = 1'bz;
        end
    endgenerate
    // GSENSOR_INT nao e usado (leitura do ADXL345 por polling a ~100 Hz).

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
        .timeout      (timeout),
        .tick_resync  (tick_resync)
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
                if (player_valid) begin
                    ch2 = {1'b0, liv_h};
                    ch1 = {1'b0, liv_t};
                    ch0 = {1'b0, liv_o};
                end else begin
                    // Sem gravidade suficiente no plano: tracos no lugar do angulo
                    ch2 = CH_DASH;
                    ch1 = CH_DASH;
                    ch0 = CH_DASH;
                end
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
                    if (player_valid) begin
                        ch2 = {1'b0, liv_h};
                        ch1 = {1'b0, liv_t};
                        ch0 = {1'b0, liv_o};
                    end else begin
                        ch2 = CH_DASH;
                        ch1 = CH_DASH;
                        ch0 = CH_DASH;
                    end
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

        // Modo calibracao (SW[9]): vale em qualquer estado e NAO altera o
        // jogo. HEX5='c', HEX4/HEX3 = par de eixos selecionado (XY/XZ/YZ;
        // axis_sel=11 cai em XY, como em angle_calc), HEX2..0 = angulo vivo
        // (tracos se player_valid=0).
        if (sw9_cal) begin
            ch5 = CH_c;
            ch4 = (axis_sel == 2'b10) ? CH_Y : CH_X;
            // axis_sel=11 e' XY reservado em angle_calc: mostra XY, nao XZ
            ch3 = ((axis_sel == 2'b00) || (axis_sel == 2'b11)) ? CH_Y : CH_Z;
            if (player_valid) begin
                ch2 = {1'b0, liv_h};
                ch1 = {1'b0, liv_t};
                ch0 = {1'b0, liv_o};
            end else begin
                ch2 = CH_DASH;
                ch1 = CH_DASH;
                ch0 = CH_DASH;
            end
        end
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

endmodule
