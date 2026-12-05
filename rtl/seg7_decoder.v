// seg7_decoder.v
// Decodificador de 7 segmentos ativo em nivel BAIXO (0 acende).
// bit[7] = ponto decimal (ativo baixo). bits[6:0] = g f e d c b a.
// Codigos de caractere (5 bits):
//   0..9  -> digitos
//   10    -> 'A'
//   11    -> 'P'
//   12    -> 'L'
//   13    -> 'Y'
//   14    -> 'r'
//   15    -> 'S'
//   16    -> 'c'
//   17    -> '-' (traco)
//   18    -> branco (apagado)
//   19    -> 'E'
//   20    -> 'X'   (modo calibracao: par de eixos)
//   21    -> 'Z'   (modo calibracao: par de eixos)
// Verilog-2001.

module seg7_decoder (
    input  wire [4:0] char_code,
    input  wire       dp_on,       // 1 = acende o ponto decimal
    output reg  [7:0] seg          // ativo baixo
);

    reg [6:0] pat; // padrao ativo alto (g f e d c b a)

    always @(*) begin
        case (char_code)
            5'd0:  pat = 7'h3F; // 0
            5'd1:  pat = 7'h06; // 1
            5'd2:  pat = 7'h5B; // 2
            5'd3:  pat = 7'h4F; // 3
            5'd4:  pat = 7'h66; // 4
            5'd5:  pat = 7'h6D; // 5
            5'd6:  pat = 7'h7D; // 6
            5'd7:  pat = 7'h07; // 7
            5'd8:  pat = 7'h7F; // 8
            5'd9:  pat = 7'h6F; // 9
            5'd10: pat = 7'h77; // A
            5'd11: pat = 7'h73; // P
            5'd12: pat = 7'h38; // L
            5'd13: pat = 7'h6E; // Y
            5'd14: pat = 7'h50; // r
            5'd15: pat = 7'h6D; // S
            5'd16: pat = 7'h58; // c
            5'd17: pat = 7'h40; // -
            5'd18: pat = 7'h00; // branco
            5'd19: pat = 7'h79; // E
            5'd20: pat = 7'h36; // X (b,c,e,f,g)
            5'd21: pat = 7'h5D; // Z (a,g,e,d)
            default: pat = 7'h00;
        endcase
    end

    always @(*) begin
        seg[6:0] = ~pat;               // ativo baixo
        seg[7]   = dp_on ? 1'b0 : 1'b1; // DP ativo baixo
    end

endmodule
