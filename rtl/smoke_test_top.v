// smoke_test_top.v
// Revisão de smoke test para DE10-Lite (MAX 10).
// LEDR = SW.
// Os 6 displays acendem um segmento por vez em rotação (4 Hz).
// Ponto decimal de HEX0 acende com KEY[0] pressionado,
// ponto decimal de HEX1 acende com KEY[1].

`timescale 1ns / 1ps

module smoke_test_top (
    input  wire        MAX10_CLK1_50,     // 50 MHz
    input  wire [1:0]  KEY,               // KEY[0]=DP HEX0, KEY[1]=DP HEX1
    input  wire [9:0]  SW,                // LEDR = SW
    output wire [7:0]  HEX0, HEX1, HEX2, HEX3, HEX4, HEX5,
    output wire [9:0]  LEDR
);

    // ---------- LEDR = SW ----------
    assign LEDR = SW;

    // ---------- Rotador de segmentos (4 Hz: mudança a cada 250 ms) ----------
    // count de ticks de 10 ms: 25 ticks = 250 ms
    reg [6:0] cnt_rot;
    reg [2:0] seg_idx;
    always @(posedge MAX10_CLK1_50) begin
        if (cnt_rot >= 7'd24) begin
            cnt_rot <= 7'd0;
            if (seg_idx == 3'd5)
                seg_idx <= 3'd0;
            else
                seg_idx <= seg_idx + 1'd1;
        end else begin
            cnt_rot <= cnt_rot + 1'd1;
        end
    end

    // Segmento ativo: um segmento em 6 (um por vez, rotaciona)
    // Usamos um codigo que acende um segmento (bits do codigo ativo em baixo = ativo)
    // Codigo para "segmento g" (bit 6 = 0) -> 7'h40
    reg [6:0] seg_active;
    always @(*) begin
        case (seg_idx)
            3'd0: seg_active = 7'h40;
            3'd1: seg_active = 7'h20;
            3'd2: seg_active = 7'h10;
            3'd3: seg_active = 7'h08;
            3'd4: seg_active = 7'h04;
            3'd5: seg_active = 7'h02;
            default: seg_active = 7'h00;
        endcase
    end

    // ---------- Atribuicao dos 6 displays ----------
    // Todos os 6 display mostram o mesmo segmento ativo (um segmento por vez).
    // bit 7 = ponto decimal (ativo baixo: 0 acende).
    // HEX0 dp acende com KEY[0] pressionado; HEX1 dp com KEY[1] pressionado.
    wire dp_hex0 = (KEY[0] == 1'b0);
    wire dp_hex1 = (KEY[1] == 1'b0);

    assign HEX0 = {dp_hex0, seg_active};
    assign HEX1 = {dp_hex1, seg_active};
    assign HEX2 = {1'b1, seg_active};
    assign HEX3 = {1'b1, seg_active};
    assign HEX4 = {1'b1, seg_active};
    assign HEX5 = {1'b1, seg_active};

endmodule
