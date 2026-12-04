// sync_debounce_edge.v
// Sincronizador de 2 FFs + debounce (~20 ms) + detector de borda.
// Entradas assíncronas -> saídas síncronas ao domínio de 50 MHz.
// Versão Verilog-2001 (sem SystemVerilog).

module sync_debounce_edge #(
    parameter DEBOUNCE_MS = 20,           // tempo de debounce em ms
    parameter CLK_FREQ_HZ = 50000000      // frequência do clock em Hz
)(
    input  wire clk,                      // clock 50 MHz
    input  wire rst,                      // reset síncrono interno
    input  wire async_in,                 // sinal assíncrono (botão/chave)
    output wire sync_out,                 // sinal sincronizado e estável
    output wire rising_edge,              // pulso de 1 clock na borda de subida
    output wire falling_edge              // pulso de 1 clock na borda de descida
);

    // Contador de debounce: conta ticks de 1 ms
    localparam DEBOUNCE_COUNT = (CLK_FREQ_HZ / 1000) * DEBOUNCE_MS;
    localparam CNT_WIDTH = $clog2(DEBOUNCE_COUNT + 1);

    reg [CNT_WIDTH-1:0] debounce_cnt;
    reg [1:0]           sync_reg;         // 2 FFs de sincronização
    reg                 stable_reg;       // sinal estabilizado após debounce
    reg                 stable_prev;      // registro anterior para detecção de borda

    // Sincronizador de 2 FFs + debounce
    always @(posedge clk) begin
        if (rst) begin
            sync_reg     <= {2{async_in}};
            debounce_cnt <= {CNT_WIDTH{1'b0}};
            stable_reg   <= async_in;
            stable_prev  <= async_in;
        end else begin
            // Sincronização de 2 FFs
            sync_reg[0] <= async_in;
            sync_reg[1] <= sync_reg[0];

            // Debounce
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

            // Detecção de borda (comparação com ciclo anterior)
            stable_prev <= stable_reg;
        end
    end

    assign sync_out      = stable_reg;
    assign rising_edge   =  stable_reg & ~stable_prev;
    assign falling_edge  = ~stable_reg &  stable_prev;

endmodule
