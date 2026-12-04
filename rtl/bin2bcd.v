// bin2bcd.v
// Conversao binario -> BCD por double-dabble (combinacional).
// WIDTH = bits de entrada, DIGITS = numero de digitos BCD.
// Ex.: score (0..1000) -> WIDTH=11, DIGITS=4; angulo (0..180) -> WIDTH=8, DIGITS=3.
// Verilog-2001.

module bin2bcd #(
    parameter WIDTH  = 8,
    parameter DIGITS = 3
)(
    input  wire [WIDTH-1:0]     bin,
    output reg  [4*DIGITS-1:0]  bcd
);

    integer i;
    integer j;
    reg [4*DIGITS-1:0] tmp;

    always @(*) begin
        tmp = {4*DIGITS{1'b0}};
        for (i = WIDTH-1; i >= 0; i = i - 1) begin
            // Se algum digito BCD >= 5, soma 3
            for (j = 0; j < DIGITS; j = j + 1) begin
                if (tmp[4*j +: 4] >= 4'd5)
                    tmp[4*j +: 4] = tmp[4*j +: 4] + 4'd3;
            end
            // Desloca para a esquerda e insere o bit
            tmp = {tmp[4*DIGITS-2:0], bin[i]};
        end
        bcd = tmp;
    end

endmodule
