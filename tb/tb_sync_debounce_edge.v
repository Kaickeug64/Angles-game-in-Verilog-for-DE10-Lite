// tb_sync_debounce_edge.v
// Testbench autoverificavel do sincronizador + debounce + bordas.
// Usa DEBOUNCE_MS=1 e clock de 1 MHz para acelerar a simulacao.

`timescale 1ns / 1ps

module tb_sync_debounce_edge;

    reg  clk;
    reg  rst;
    reg  async_in;
    wire sync_out;
    wire rising_edge;
    wire falling_edge;
    wire any_edge;

    integer errors = 0;
    integer t0;
    integer elapsed;

    sync_debounce_edge #(
        .DEBOUNCE_MS(1),
        .CLK_FREQ_HZ(1000000)
    ) dut (
        .clk         (clk),
        .rst         (rst),
        .async_in    (async_in),
        .sync_out    (sync_out),
        .rising_edge (rising_edge),
        .falling_edge(falling_edge),
        .any_edge    (any_edge)
    );

    initial clk = 1'b0;
    always #500 clk = ~clk; // 1 MHz

    initial begin
        $display("=== Teste sync_debounce_edge ===");
        rst = 1'b1;
        async_in = 1'b0;
        repeat (3) @(posedge clk);
        #1;
        rst = 1'b0;
        repeat (2) @(posedge clk);
        #1;

        if (sync_out !== 1'b0) begin
            $display("FALHA: sync_out inicial != 0");
            errors = errors + 1;
        end

        // Borda de subida com debounce.
        t0 = $time;
        async_in = 1'b1;
        #500000; // 0.5 ms < 1 ms de debounce
        if (sync_out !== 1'b0) begin
            $display("FALHA: sync_out mudou antes do debounce");
            errors = errors + 1;
        end

        wait (rising_edge);
        #1;
        elapsed = $time - t0;
        if (sync_out !== 1'b1) begin
            $display("FALHA: sync_out != 1 apos subida estavel");
            errors = errors + 1;
        end
        if (elapsed < 900000 || elapsed > 1200000) begin
            $display("FALHA: tempo de debounce subida=%0d ns (esperado ~1 ms)", elapsed);
            errors = errors + 1;
        end else begin
            $display("OK   : subida apos %0d ns", elapsed);
        end

        // any_edge tambem pulsa na subida (ja consumimos rising_edge).
        // Borda de descida com debounce.
        t0 = $time;
        async_in = 1'b0;
        #500000;
        if (sync_out !== 1'b1) begin
            $display("FALHA: sync_out mudou antes do debounce na descida");
            errors = errors + 1;
        end

        wait (falling_edge);
        #1;
        elapsed = $time - t0;
        if (sync_out !== 1'b0) begin
            $display("FALHA: sync_out != 0 apos descida estavel");
            errors = errors + 1;
        end
        if (elapsed < 900000 || elapsed > 1200000) begin
            $display("FALHA: tempo de debounce descida=%0d ns", elapsed);
            errors = errors + 1;
        end else begin
            $display("OK   : descida apos %0d ns", elapsed);
        end

        // Glitch mais curto que o debounce nao deve mudar a saida.
        async_in = 1'b1;
        #100000; // 0.1 ms
        async_in = 1'b0;
        #1500000;
        if (sync_out !== 1'b0) begin
            $display("FALHA: glitch curto alterou sync_out");
            errors = errors + 1;
        end else begin
            $display("OK   : glitch curto rejeitado");
        end

        if (errors == 0)
            $display("=== TODOS OS TESTES PASSARAM ===");
        else
            $display("=== %0d TESTE(S) FALHARAM ===", errors);

        $finish;
    end

endmodule
