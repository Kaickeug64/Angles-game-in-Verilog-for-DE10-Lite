// lfsr_rng.v
// LFSR de 16 bits correndo livre. A saida "angle" e continuamente atualizada
// (0..180). O FSM do jogo amostra esse valor no instante do pulso GERAR.
// Mapeamento para 0..180 por modulo 181 (vies desprezivel: 65536 = 362*181 + 74).
// Verilog-2001.

module lfsr_rng #(
    parameter [15:0] SEED = 16'hACE1
)(
    input  wire        clk,
    input  wire        rst,
    output reg  [7:0]  angle      // 0..180
);

    reg [15:0] lfsr;

    // Polinomio x^16 + x^14 + x^13 + x^11 + 1
    always @(posedge clk) begin
        if (rst)
            lfsr <= SEED;
        else
            lfsr <= {lfsr[14:0], lfsr[15] ^ lfsr[13] ^ lfsr[12] ^ lfsr[10]};
    end

    // Mapeamento combinacional para 0..180
    always @(*) begin
        angle = lfsr % 181;
    end

endmodule
