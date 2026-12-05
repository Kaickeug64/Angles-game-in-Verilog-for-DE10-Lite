// lfsr_rng.v
// LFSR de 16 bits correndo livre. Sorteio por rejeicao: amostra lfsr[7:0]
// e descarta valores > 180, tentando de novo no ciclo seguinte.
// A saida "angle" mantem o ultimo valor aceito (0..180).
// Verilog-2001.

module lfsr_rng #(
    parameter [15:0] SEED = 16'hACE1
)(
    input  wire        clk,
    input  wire        rst,
    output reg  [7:0]  angle      // 0..180 (ultimo valor aceito)
);

    localparam [7:0] ANGLE_MAX = 8'd180;

    reg [15:0] lfsr;

    // Polinomio x^16 + x^14 + x^13 + x^11 + 1 (periodo maximo 65535)
    always @(posedge clk) begin
        if (rst) begin
            lfsr  <= SEED;
            angle <= 8'd90;
        end else begin
            lfsr <= {lfsr[14:0], lfsr[15] ^ lfsr[13] ^ lfsr[12] ^ lfsr[10]};
            if (lfsr[7:0] <= ANGLE_MAX)
                angle <= lfsr[7:0];
        end
    end

endmodule
