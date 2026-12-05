// adxl345_model.v (APENAS testbench — nao sintetizar)
// Modelo comportamental do ADXL345 em SPI modo 3 (CPOL=1, CPHA=1):
//   - entrada amostrada na subida do SCLK; saida (MISO/SDIO) muda na descida.
//   - Power-on em 4 fios; o bit SPI (D6, 0x40) de DATA_FORMAT (0x31) comuta para
//     3 fios (responde em SDIO) quando escrito — como no chip real.
//   - Protocolo: byte0 = R/W(7) MB(6) endereco(5:0); MB faz auto-incremento.
// TBs podem ler regmap[] e ajustar data_x/data_y/data_z hierarquicamente
// e desligar a resposta (enable_resp=0) para simular sensor ausente.

`timescale 1ns / 1ps

module adxl345_model #(
    parameter DEV_ID = 8'hE5
)(
    input  wire       cs_n,
    input  wire       sclk,
    input  wire       mosi_in,
    output wire       miso_out,
    inout  wire       sdio,
    input  wire       enable_resp
);

    reg [7:0]  regmap [0:63];
    reg signed [15:0] data_x, data_y, data_z;

    reg        mode3_cur;              // bit SPI de DATA_FORMAT
    reg [7:0]  shift_in;
    reg [6:0]  sampled;                // bits amostrados desde a descida do CS
    reg [6:0]  rd_addr;
    reg [6:0]  wr_addr;
    reg        is_read;
    reg [7:0]  tx_cur;
    reg        drv_en, drv_val;

    wire sel = ~cs_n;

    function [7:0] get_reg;
        input [6:0] a;
        begin
            case (a)
                7'h00: get_reg = DEV_ID;
                7'h32: get_reg = data_x[7:0];
                7'h33: get_reg = data_x[15:8];
                7'h34: get_reg = data_y[7:0];
                7'h35: get_reg = data_y[15:8];
                7'h36: get_reg = data_z[7:0];
                7'h37: get_reg = data_z[15:8];
                default: get_reg = regmap[a[5:0]];
            endcase
        end
    endfunction

    initial begin
        mode3_cur = 1'b0;
        shift_in  = 8'd0;
        sampled   = 7'd0;
        rd_addr   = 7'd0;
        wr_addr   = 7'd0;
        is_read   = 1'b0;
        tx_cur    = 8'd0;
        drv_en    = 1'b0;
        drv_val   = 1'b0;
        data_x    = 16'sd0;
        data_y    = 16'sd0;
        data_z    = 16'sd0;
        regmap[0] = DEV_ID;
    end

    wire in_bit = mode3_cur ? sdio : mosi_in;

    // Amostragem na subida do SCLK (1a subida apos CS: bit 7 do comando)
    always @(posedge sclk or negedge sel) begin
        if (!sel) begin
            shift_in <= 8'd0;
            sampled  <= 7'd0;
            rd_addr  <= 7'd0;
            wr_addr  <= 7'd0;
            is_read  <= 1'b0;
        end else begin
            shift_in <= {shift_in[6:0], in_bit};
            sampled  <= sampled + 1'b1;
            if (sampled == 7'd7) begin
                // Fim do byte de comando (bits 7..0 = {shift_in[6:0], in_bit})
                is_read <= shift_in[6];
                rd_addr <= {1'b0, shift_in[4:0], in_bit};
                wr_addr <= {1'b0, shift_in[4:0], in_bit};
                tx_cur  <= get_reg({1'b0, shift_in[4:0], in_bit});
            end else if ((sampled >= 7'd15) && (((sampled + 7'd1) % 8) == 0)) begin
                // Fim de um byte de dados
                if (is_read) begin
                    rd_addr <= rd_addr + 1'b1;
                    tx_cur  <= get_reg(rd_addr + 1'b1);
                end else begin
                    if (wr_addr != 7'd0)
                        regmap[wr_addr[5:0]] <= {shift_in[6:0], in_bit};
                    if (wr_addr == 7'h31)
                        mode3_cur <= shift_in[5]; // bit6 (SPI) do byte escrito
                    wr_addr <= wr_addr + 1'b1;
                end
            end
        end
    end

    // Apresentacao da saida na descida do SCLK, na fase de dados de leitura
    always @(negedge sclk or negedge sel) begin
        if (!sel) begin
            drv_en  <= 1'b0;
            drv_val <= 1'b0;
        end else if (enable_resp && is_read && (sampled >= 7'd8)) begin
            drv_en  <= 1'b1;
            drv_val <= tx_cur[7 - ((sampled - 8) % 8)];
        end else begin
            drv_en <= 1'b0;
        end
    end

    assign miso_out = (!mode3_cur && drv_en) ? drv_val : 1'b0;
    assign sdio     = (mode3_cur && drv_en) ? drv_val : 1'bz;

endmodule
