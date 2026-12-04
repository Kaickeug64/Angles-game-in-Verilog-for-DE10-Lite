// tb_score_calc.v
// Testbench auto-verificavel do modulo score_calc.
// Verifica casos conhecidos de pontuacao.

`timescale 1ns / 1ps

module tb_score_calc;

    reg  [7:0]  target, player;
    reg  [3:0]  time_used;
    wire [15:0] score;

    score_calc #(.E_MAX(45), .ACCEPT_SUPPLEMENT(1)) dut (
        .target    (target),
        .player    (player),
        .time_used (time_used),
        .score     (score)
    );

    integer diffs: integer errors = 0;

    task check;
        input [7:0]  t;
        input [7:0]  p;
        input [3:0]  tm;
        input integer lo;   // faixa aceitavel minima
        input integer hi;   // faixa aceitavel maxima
        begin
            target = t; player = p; time_used = tm;
            #1;
            if (score < lo || score > hi) begin
                $display("FALHA: T=%0d P=%0d t=%0d -> score=%0d (esperado %0d..%0d)",
                         t, p, tm, score, lo, hi);
                errors = errors + 1;
            end else begin
                $display("OK   : T=%0d P=%0d t=%0d -> score=%0d", t, p, tm, score);
            end
        end
    endtask

    initial begin
        $display("=== Teste score_calc ===");

        // Acerto perfeito, rapido -> pontuacao maxima (~1000)
        check(8'd90,  8'd90,  4'd0, 990, 1000);
        // Acerto perfeito, lento (t=10) -> peso de tempo minimo (85%)
        check(8'd90,  8'd90,  4'd10, 840, 860);
        // Erro grande (>= E_MAX=45) -> 0
        check(8'd90,  8'd10,  4'd0, 0, 0);
        // Erro medio (22 graus) -> pontuacao intermediaria
        check(8'd90,  8'd68,  4'd0, 200, 350);
        // Suplemento: alvo 30, jogador 150 (180-30=150) -> erro 0
        check(8'd30,  8'd150, 4'd0, 990, 1000);
        // Limites: target=0
        check(8'd0,   8'd0,   4'd0, 990, 1000);
        // Limites: target=180
        check(8'd180, 8'd180, 4'd0, 990, 1000);

        if (errors == 0)
            $display("=== TODOS OS TESTES PASSARAM ===");
        else
            $display("=== %0d TESTE(S) FALHARAM ===", errors);

        $finish;
    end

endmodule