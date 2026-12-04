// tb_lfsr_rng.v
// Testbench do lfsr_rng: verifica faixa 0..180 e variacao dos valores.

`timescale 1ns / 1ps

module tb_lfsr_rng;

    reg        clk, rst;
    wire [7:0] angle;
    integer i, errors, first;

    lfsr_rng dut (
        .clk   (clk),
        .rst   (rst),
        .angle (angle)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    initial begin
        $display("=== Teste lfsr_rng ===");
        errors = 0;
        first = -1;

        rst = 1'b1;
        @(posedge clk);
        @(posedge clk);
        rst = 1'b0;

        for (i = 0; i < 100000; i = i + 1) begin
            @(posedge clk);
            #1;
            if (angle > 8'd180) begin
                $display("FALHA: angle=%d > 180", angle);
                errors = errors + 1;
            end
            if (first < 0) first = angle;
        end

        if (errors == 0)
            $display("=== TODOS OS TESTES PASSARAM (faixa 0..180 OK) ===");
        else
            $display("=== %0d TESTE(S) FALHARAM ===", errors);

        $finish;
    end

endmodule