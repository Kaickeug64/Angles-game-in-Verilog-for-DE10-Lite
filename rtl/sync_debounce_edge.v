// sync_debounce_edge.v
// Sincronizador de 2 FFs + debounce (~20 ms) + detectores de borda.
// Entradas assincronas -> saidas sincronas ao dominio do clock.
// "any_edge" pulsa em qualquer transicao (usado para SW[0]).
// Para botoes ativos-baixo, inverter o sinal antes de entrar aqui.
// Verilog-2001.

module sync_debounce_edge #(
    parameter integer DEBOUNCE_MS = 20,
    parameter integer CLK_FREQ_HZ = 50000000
)(
    input  wire clk,
    input  wire rst,
    input  wire async_in,
    output wire sync_out,
    output wire rising_edge,
    output wire falling_edge,
    output wire any_edge
);

    localparam integer DEBOUNCE_COUNT = (CLK_FREQ_HZ / 1000) * DEBOUNCE_MS;
    localparam integer CNT_WIDTH = $clog2(DEBOUNCE_COUNT + 1);

    reg [CNT_WIDTH-1:0] debounce_cnt;
    reg [1:0]           sync_reg;
    reg                 stable_reg;
    reg                 stable_prev;

    always @(posedge clk) begin
        if (rst) begin
            sync_reg     <= {2{async_in}};
            debounce_cnt <= {CNT_WIDTH{1'b0}};
            stable_reg   <= async_in;
            stable_prev  <= async_in;
        end else begin
            // Sincronizacao de 2 FFs
            sync_reg[0] <= async_in;
            sync_reg[1] <= sync_reg[0];

            // Debounce: exige DEBOUNCE_MS estavel para mudar stable_reg
            if (sync_reg[1] != stable_reg) begin
                if (debounce_cnt != DEBOUNCE_COUNT) begin
                    debounce_cnt <= debounce_cnt + 1'b1;
                end else begin
                    stable_reg   <= sync_reg[1];
                    debounce_cnt <= {CNT_WIDTH{1'b0}};
                end
            end else begin
                debounce_cnt <= {CNT_WIDTH{1'b0}};
            end

            stable_prev <= stable_reg;
        end
    end

    assign sync_out     = stable_reg;
    assign rising_edge  =  stable_reg & ~stable_prev;
    assign falling_edge = ~stable_reg &  stable_prev;
    assign any_edge     =  rising_edge | falling_edge;

endmodule
