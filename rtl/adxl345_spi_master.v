// adxl345_spi_master.v
// Mestre SPI para o ADXL345 (DE10-Lite), modo 3 (CPOL=1, CPHA=1):
// SCLK em repouso ALTO, MOSI muda na borda de descida e e' amostrado pelo
// escravo na borda de subida; MISO muda na descida e e' amostrado aqui na subida.
// SCLK <= 2 MHz a partir de 50 MHz (HALF_CYCLES=13 -> 50MHz/26 = 1,92 MHz).
// ST_PRE: 10 ciclos (200 ns) com CS alto antes de cada transacao, para
// garantir o tCS,DIS >= 150 ns do datasheet entre transacoes back-to-back.
// Transacao = byte de comando (R/W + MB + endereco de 6 bits) + bytes de dados:
//   escrita: tx_len=2 (comando + dado), rx_len=0
//   leitura: tx_len=1 (comando), rx_len=N (1 ou rajada de 6)
// SPI_3WIRE=1: SDI vira SDIO bidirecional (alta impedancia na fase de leitura).
// SPI_3WIRE=0: SDI=MOSI (sempre dirigido), SDO=MISO.
// A selecao CS_N baixo = modo SPI (manual DE10-Lite p.39, Tab. 3-13).
// Verilog-2001, reset sincrono ativo em alto, sem latches.

module adxl345_spi_master #(
    parameter SPI_3WIRE   = 1,
    parameter HALF_CYCLES = 13
)(
    input  wire        clk,        // 50 MHz
    input  wire        rst,        // reset sincrono ativo em alto
    input  wire        start,      // pulso de 1 ciclo: inicia transacao
    input  wire        abort,      // pulso: abandona a transacao (volta ao repouso)
    input  wire [7:0]  cmd_byte,   // bit7=R/W, bit6=MB, bits5:0=endereco
    input  wire [7:0]  wr_data,    // byte de escrita (2o byte TX)
    input  wire [2:0]  tx_len,     // 1 ou 2 bytes transmitidos (cmd [+ dado])
    input  wire [2:0]  rx_len,     // 0..6 bytes recebidos apos o TX
    output reg         busy,
    output reg         done,       // pulso de 1 ciclo ao terminar (sem abort)
    output reg         cs_n,       // repouso = 1 (alto)
    output reg         sclk,       // repouso = 1 (CPOL=1)
    output reg         sdi_val,    // valor dirigido em SDI/SDIO
    output reg         sdi_oe,     // 1 = FPGA dirige SDI; 0 = alta impedancia
    input  wire        sdo_in,     // MISO (4 fios)
    input  wire        sdio_in,    // SDIO (3 fios)
    output reg  [47:0] rx_data     // byte0 em [7:0], byte1 em [15:8], ...
);

    localparam ST_IDLE = 2'd0;
    localparam ST_RUN  = 2'd1;
    localparam ST_FIN  = 2'd2;
    localparam ST_PRE  = 2'd3;

    reg [1:0] state;
    reg       phase_low;              // 0 = aguardando descida, 1 = aguardando subida
    reg [4:0] half_cnt;               // conta ciclos de meio-periodo do SCLK
    reg [3:0] pre_cnt;                // conta os 10 ciclos de ST_PRE (tCS,DIS)
    reg [6:0] total_bits;             // bits ja amostrados (subidas)
    reg [6:0] total_target;           // total de bits da transacao
    reg [2:0] byte_idx;               // byte corrente (0..tx_len+rx_len-1)
    reg [2:0] bit_in_byte;            // 0..7 (bit_in_byte=0 -> bit 7 do byte)
    reg [2:0] tx_len_r;
    reg [7:0] cmd_r, wr_r, tx_byte_cur, shift_rx;

    wire       miso_bit = SPI_3WIRE ? sdio_in : sdo_in;
    wire       tx_phase = (byte_idx < tx_len_r);
    wire       tick     = (half_cnt == (HALF_CYCLES - 1));
    wire [2:0] rx_idx   = byte_idx - tx_len_r;

    // Byte TX do indice i (so ha 2 bytes TX: comando e dado de escrita)
    function [7:0] tx_byte_of;
        input [2:0] idx;
        begin
            tx_byte_of = (idx == 3'd0) ? cmd_r : wr_r;
        end
    endfunction

    always @(posedge clk) begin
        if (rst) begin
            state        <= ST_IDLE;
            busy         <= 1'b0;
            done         <= 1'b0;
            cs_n         <= 1'b1;
            sclk         <= 1'b1;
            sdi_val      <= 1'b1;
            sdi_oe       <= (SPI_3WIRE == 0);
            rx_data      <= 48'd0;
            phase_low    <= 1'b0;
            half_cnt     <= 5'd0;
            pre_cnt      <= 4'd0;
            total_bits   <= 7'd0;
            total_target <= 7'd0;
            byte_idx     <= 3'd0;
            bit_in_byte  <= 3'd0;
            tx_len_r     <= 3'd0;
            cmd_r        <= 8'd0;
            wr_r         <= 8'd0;
            tx_byte_cur  <= 8'd0;
            shift_rx     <= 8'd0;
        end else begin
            case (state)
                ST_IDLE: begin
                    busy  <= 1'b0;
                    done  <= 1'b0;
                    cs_n  <= 1'b1;
                    sclk  <= 1'b1;
                    sdi_oe <= (SPI_3WIRE == 0);
                    if (start && (tx_len != 3'd0) && ((tx_len + rx_len) != 3'd0)) begin
                        cmd_r        <= cmd_byte;
                        wr_r         <= wr_data;
                        tx_len_r     <= tx_len;
                        total_target <= (tx_len + rx_len) * 8;
                        total_bits   <= 7'd0;
                        byte_idx     <= 3'd0;
                        bit_in_byte  <= 3'd0;
                        phase_low    <= 1'b0;
                        half_cnt     <= 5'd0;
                        shift_rx     <= 8'd0;
                        rx_data      <= 48'd0;
                        tx_byte_cur  <= cmd_byte;
                        pre_cnt      <= 4'd0;
                        busy         <= 1'b1;
                        state        <= ST_PRE;
                    end
                end

                ST_PRE: begin
                    // CS permanece alto por 10 ciclos antes da transacao
                    // (tCS,DIS >= 150 ns); o start ja' foi capturado em ST_IDLE.
                    done <= 1'b0;
                    if (abort) begin
                        state   <= ST_IDLE;
                        busy    <= 1'b0;
                        cs_n    <= 1'b1;
                        sclk    <= 1'b1;
                        sdi_oe  <= (SPI_3WIRE == 0);
                    end else if (pre_cnt == 4'd9) begin
                        pre_cnt     <= 4'd0;
                        cs_n        <= 1'b0;
                        sclk        <= 1'b1;
                        sdi_val     <= tx_byte_cur[7];
                        sdi_oe      <= 1'b1;
                        phase_low   <= 1'b0;
                        half_cnt    <= 5'd0;
                        state       <= ST_RUN;
                    end else begin
                        pre_cnt <= pre_cnt + 1'b1;
                    end
                end

                ST_RUN: begin
                    done <= 1'b0;
                    if (abort) begin
                        state   <= ST_IDLE;
                        busy    <= 1'b0;
                        cs_n    <= 1'b1;
                        sclk    <= 1'b1;
                        sdi_val <= 1'b1;
                        sdi_oe  <= (SPI_3WIRE == 0);
                    end else if (!tick) begin
                        half_cnt <= half_cnt + 1'b1;
                    end else begin
                        half_cnt <= 5'd0;
                        if (!phase_low) begin
                            // Borda de descida: SCLK cai e o MOSI do bit
                            // corrente e' apresentado (ou SDIO liberado na leitura)
                            phase_low <= 1'b1;
                            sclk      <= 1'b0;
                            if (tx_phase) begin
                                sdi_val <= tx_byte_cur[7 - bit_in_byte];
                                sdi_oe  <= 1'b1;
                            end else begin
                                sdi_val <= 1'b1;
                                sdi_oe  <= (SPI_3WIRE == 0);
                            end
                        end else begin
                            // Borda de subida: o escravo amostrara o MOSI;
                            // nos amostramos o MISO na fase de leitura
                            phase_low <= 1'b0;
                            sclk      <= 1'b1;
                            if (!tx_phase) begin
                                shift_rx <= {shift_rx[6:0], miso_bit};
                                if (bit_in_byte == 3'd7)
                                    rx_data[rx_idx*8 +: 8] <= {shift_rx[6:0], miso_bit};
                            end
                            if (total_bits == (total_target - 7'd1)) begin
                                state <= ST_FIN;
                            end else begin
                                total_bits <= total_bits + 1'b1;
                                if (bit_in_byte == 3'd7) begin
                                    bit_in_byte <= 3'd0;
                                    byte_idx    <= byte_idx + 1'b1;
                                    tx_byte_cur <= tx_byte_of(byte_idx + 1'b1);
                                end else begin
                                    bit_in_byte <= bit_in_byte + 1'b1;
                                end
                            end
                        end
                    end
                end

                ST_FIN: begin
                    // Espera meio periodo com SCLK alto antes de subir o CS
                    if (abort) begin
                        state   <= ST_IDLE;
                        busy    <= 1'b0;
                        done    <= 1'b0;
                        cs_n    <= 1'b1;
                        sclk    <= 1'b1;
                        sdi_oe  <= (SPI_3WIRE == 0);
                    end else if (!tick) begin
                        half_cnt <= half_cnt + 1'b1;
                    end else begin
                        half_cnt <= 5'd0;
                        state    <= ST_IDLE;
                        busy     <= 1'b0;
                        done     <= 1'b1;
                        cs_n     <= 1'b1;
                        sclk     <= 1'b1;
                        sdi_val  <= 1'b1;
                        sdi_oe   <= (SPI_3WIRE == 0);
                    end
                end

                default: begin
                    state <= ST_IDLE;
                    busy  <= 1'b0;
                    cs_n  <= 1'b1;
                    sclk  <= 1'b1;
                end
            endcase
        end
    end

endmodule
