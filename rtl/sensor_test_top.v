// sensor_test_top.v
// Top de teste do sensor (revisoes sensor_test_3wire / sensor_test_4wire):
// instancia adxl345_ctrl + angle_calc e mostra os resultados nos HEX/LEDR
// para conferencia em bancada, sem depender do jogo (ver docs/TESTE_SENSOR.md).
//   SW[1:0]  valor em HEX3..0 (decimal com sinal; sinal em HEX4):
//            00=ax  01=ay  10=az  11=angle_live; HEX5 = letra do item
//   SW[4]=1  HEX1..0 mostram o byte de DEVID lido em hexadecimal (HEX5='d')
//   SW[8:7]  axis_sel (00=XY 01=XZ 10=YZ)   SW[5]=sw_rot90  SW[6]=sw_flip
//   LEDR[0]=init_done [1]=devid_ok [2]=sensor_error [3]=angle_valid
//   LEDR[9]  alterna a cada sample_valid
// SPI_3WIRE seleciona a variante: 1 = SDIO 3 fios (padrao), 0 = 4 fios.
// Na revisao sensor_test_4wire o .qsf define a macro SPI_4WIRE, que muda o
// padrao do parametro para 0 (mecanismo comprovado no Quartus 25.1).
// Reset interno por contador (power-on); botoes nunca sao reset (CONTRATO).
// Verilog-2001.

module sensor_test_top #(
`ifdef SPI_4WIRE
    parameter SPI_3WIRE = 0
`else
    parameter SPI_3WIRE = 1
`endif
)(
    input  wire        MAX10_CLK1_50,
    input  wire [1:0]  KEY,              // nao usado (botoes nao sao reset)
    input  wire [9:0]  SW,
    output wire [7:0]  HEX0, HEX1, HEX2, HEX3, HEX4, HEX5,
    output wire [9:0]  LEDR,
    output wire        GSENSOR_CS_N,
    output wire        GSENSOR_SCLK,
    inout  wire        GSENSOR_SDI,      // 3 fios: SDIO; 4 fios: MOSI
    inout  wire        GSENSOR_SDO,      // 4 fios: MISO (FPGA nunca dirige)
    input  wire [2:1]  GSENSOR_INT       // nao usado (leitura por polling)
);

    // ---------- Reset interno por contador (power-on, sincrono) ----------
    // Valor inicial de declaracao = estado de power-up no MAX10 (sem bloco initial)
    reg [19:0] por_cnt = 20'd0;
    always @(posedge MAX10_CLK1_50) begin
        if (por_cnt < 20'd1000000)
            por_cnt <= por_cnt + 1'b1;
    end
    wire rst_int = (por_cnt < 20'd1000000);

    // ---------- SW[8:0] com sincronizador + debounce de 20 ms ----------
    wire [8:0] sw_sync;
    genvar gi;
    generate
        for (gi = 0; gi < 9; gi = gi + 1) begin : g_db
            sync_debounce_edge u_db (
                .clk(MAX10_CLK1_50), .rst(rst_int), .async_in(SW[gi]),
                .sync_out(sw_sync[gi]), .rising_edge(), .falling_edge()
            );
        end
    endgenerate

    // ---------- Sensor ----------
    wire signed [15:0] ax, ay, az;
    wire sample_valid, init_done, devid_ok, sensor_error;
    wire [7:0] devid_byte;
    wire spi_cs_n, spi_sclk, spi_sdi_val, spi_sdi_oe;

    adxl345_ctrl #(.SPI_3WIRE(SPI_3WIRE)) u_sensor (
        .clk(MAX10_CLK1_50), .rst(rst_int), .devid_byte(devid_byte),
        .ax(ax), .ay(ay), .az(az), .sample_valid(sample_valid),
        .init_done(init_done), .devid_ok(devid_ok), .sensor_error(sensor_error),
        .spi_cs_n(spi_cs_n), .spi_sclk(spi_sclk),
        .spi_sdi_val(spi_sdi_val), .spi_sdi_oe(spi_sdi_oe),
        .spi_sdo_in(GSENSOR_SDO), .spi_sdio_in(GSENSOR_SDI)
    );

    assign GSENSOR_CS_N = spi_cs_n;
    assign GSENSOR_SCLK = spi_sclk;
    assign GSENSOR_SDI  = spi_sdi_oe ? spi_sdi_val : 1'bz;
    assign GSENSOR_SDO  = 1'bz;

    // ---------- Angulo ----------
    wire [7:0] angle_live, angle_lag;
    wire angle_valid, angle_update;

    angle_calc u_angle (
        .clk(MAX10_CLK1_50), .rst(rst_int),
        .ax(ax), .ay(ay), .az(az), .sample_valid(sample_valid),
        .axis_sel(sw_sync[8:7]), .sw_rot90(sw_sync[5]), .sw_flip(sw_sync[6]),
        .angle_live(angle_live), .angle_lag(angle_lag),
        .angle_valid(angle_valid), .angle_update(angle_update)
    );

    // LEDR[9] alterna a cada amostra
    reg led9;
    always @(posedge MAX10_CLK1_50) begin
        if (rst_int)
            led9 <= 1'b0;
        else if (sample_valid)
            led9 <= ~led9;
    end
    assign LEDR = {led9, 5'b00000, angle_valid, sensor_error, devid_ok, init_done};

    // ---------- Valor selecionado para exibicao ----------
    reg signed [15:0] sel_val;
    always @(*) begin
        case (sw_sync[1:0])
            2'b00:   sel_val = ax;
            2'b01:   sel_val = ay;
            2'b10:   sel_val = az;
            default: sel_val = {8'd0, angle_live};
        endcase
    end

    // Magnitude (satura em 9999 para caber nos 4 digitos)
    wire [16:0] mag17 = sel_val[15] ? (17'h10000 - {1'b0, sel_val[15:0]})
                                    : {1'b0, sel_val[15:0]};
    wire [15:0] mag_disp = (mag17 > 17'd9999) ? 16'd9999 : mag17[15:0];

    wire [15:0] bcd;
    bin2bcd #(.WIDTH(16), .DIGITS(4)) u_bcd (
        .bin(mag_disp), .bcd(bcd)
    );

    // ---------- Decodificadores 7 segmentos ----------
    wire devid_mode = sw_sync[4];

    reg [4:0] letter_code;
    always @(*) begin
        case (sw_sync[1:0])
            2'b00:   letter_code = 5'd10; // A (ax)
            2'b01:   letter_code = 5'd13; // Y (ay)
            2'b10:   letter_code = 5'd18; // az: letra desenhada direto (Z)
            default: letter_code = 5'd12; // L (angle_live)
        endcase
    end

    wire [4:0] sign_code = (!devid_mode && sel_val[15]) ? 5'd17 : 5'd18; // '-' ou branco

    wire [7:0] seg0, seg1, seg2, seg3, seg4, seg5;
    seg7_decoder u_dec0 (.char_code({1'b0, bcd[3:0]}),  .dp_on(1'b0), .seg(seg0));
    seg7_decoder u_dec1 (.char_code({1'b0, bcd[7:4]}),  .dp_on(1'b0), .seg(seg1));
    seg7_decoder u_dec2 (.char_code({1'b0, bcd[11:8]}), .dp_on(1'b0), .seg(seg2));
    seg7_decoder u_dec3 (.char_code({1'b0, bcd[15:12]}), .dp_on(1'b0), .seg(seg3));
    seg7_decoder u_dec4 (.char_code(sign_code),          .dp_on(1'b0), .seg(seg4));
    seg7_decoder u_dec5 (.char_code(letter_code),        .dp_on(1'b0), .seg(seg5));

    // Digitos hexadecimais diretos (o seg7_decoder nao tem B,C,D,F)
    function [6:0] hex_seg;
        input [3:0] nib;
        reg [6:0] pat;
        begin
            case (nib)
                4'h0: pat = 7'h3F;
                4'h1: pat = 7'h06;
                4'h2: pat = 7'h5B;
                4'h3: pat = 7'h4F;
                4'h4: pat = 7'h66;
                4'h5: pat = 7'h6D;
                4'h6: pat = 7'h7D;
                4'h7: pat = 7'h07;
                4'h8: pat = 7'h7F;
                4'h9: pat = 7'h6F;
                4'hA: pat = 7'h77;
                4'hB: pat = 7'h7C;
                4'hC: pat = 7'h39;
                4'hD: pat = 7'h5E;
                4'hE: pat = 7'h79;
                default: pat = 7'h71; // F
            endcase
            hex_seg = ~pat;
        end
    endfunction

    localparam SEG_BLANK = 8'h7F;          // tudo apagado, dp apagado
    localparam SEG_Z     = 8'hA4;          // ~7'h5B com dp apagado (bit7=1)
    localparam SEG_DLO   = 8'hA1;          // ~7'h5E com dp apagado

    assign HEX0 = devid_mode ? {1'b1, hex_seg(devid_byte[3:0])} : seg0;
    assign HEX1 = devid_mode ? {1'b1, hex_seg(devid_byte[7:4])} : seg1;
    assign HEX2 = devid_mode ? SEG_BLANK : seg2;
    assign HEX3 = devid_mode ? SEG_BLANK : seg3;
    assign HEX4 = devid_mode ? SEG_BLANK : seg4;
    assign HEX5 = devid_mode ? SEG_DLO :
                  (sw_sync[1:0] == 2'b10) ? SEG_Z : seg5;

endmodule
