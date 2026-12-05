// tb_lfsr_rng.v
// Testbench autoverificavel do lfsr_rng com sorteio por rejeicao.
// Verifica faixa 0..180 e cobertura de todos os valores 0..180.

`timescale 1ns / 1ps

module tb_lfsr_rng;

    reg        clk, rst;
    wire [7:0] angle;
    integer    i;
    integer    errors;
    integer    seen [0:180];
    integer    covered;
    integer    cycle;

    lfsr_rng dut (
        .clk   (clk),
        .rst   (rst),
        .angle (angle)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    initial begin
        $display("=== Teste lfsr_rng (rejeicao e cobertura 0..180) ===");
        errors = 0;

        for (i = 0; i <= 180; i = i + 1)
            seen[i] = 0;

        rst = 1'b1;
        repeat (3) @(posedge clk);
        #1;
        rst = 1'b0;

        // 300k ciclos: o LFSR de 16 bits percorre todos os estados; o byte
        // baixo aceito cobre 0..180 com folga.
        for (cycle = 0; cycle < 300000; cycle = cycle + 1) begin
            @(posedge clk);
            #1;
            if (angle > 8'd180) begin
                $display("FALHA: angle=%0d > 180", angle);
                errors = errors + 1;
            end else begin
                seen[angle] = 1;
            end
        end

        covered = 0;
        for (i = 0; i <= 180; i = i + 1)
            if (seen[i])
                covered = covered + 1;

        if (covered != 181) begin
            $display("FALHA: cobertura=%0d/181", covered);
            errors = errors + 1;
        end else begin
            $display("OK   : cobertura completa 0..180");
        end

        if (errors == 0)
            $display("=== TODOS OS TESTES PASSARAM ===");
        else
            $display("=== %0d TESTE(S) FALHARAM ===", errors);

        $finish;
    end

endmodule
