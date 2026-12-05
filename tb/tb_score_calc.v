// tb_score_calc.v
// Testbench autoverificavel do score_calc (interface com pipeline).
// Varre err 0..45 x time_ds 0..100 contra um modelo de referencia no TB.
// Erro 0 com t_ds <= 10 deve ser EXATAMENTE 1000.
// Demais casos: tolerancia de 1 ponto em relacao ao modelo arredondado.

`timescale 1ns / 1ps

module tb_score_calc;

    reg         clk;
    reg         rst;
    reg         start;
    reg  [7:0]  target;
    reg  [7:0]  player;
    reg  [7:0]  time_ds;
    wire [15:0] score;
    wire        done;

    score_calc #(.E_MAX(45), .ACCEPT_SUPPLEMENT(1)) dut (
        .clk     (clk),
        .rst     (rst),
        .start   (start),
        .target  (target),
        .player  (player),
        .time_ds (time_ds),
        .score   (score),
        .done    (done)
    );

    integer errors = 0;
    integer e;
    integer td;
    integer got;
    integer expect;
    integer diff;

    initial clk = 1'b0;
    always #5 clk = ~clk;

    function integer ref_score;
        input integer err;
        input integer tds;
        real p;
        real tf;
        real w;
        real s;
        integer emax;
        begin
            emax = 45;
            if (err >= emax)
                p = 0.0;
            else begin
                p = (emax - err) * 1.0 / emax;
                p = p * p;
            end

            if (tds <= 10)
                tf = 1.0;
            else begin
                tf = 1.0 - ((tds - 10) * 1.0 / 90.0);
                if (tf < 0.0) tf = 0.0;
            end

            w = 0.85 + 0.15 * tf;
            s = 1000.0 * p * w;
            ref_score = $rtoi(s + 0.5);
        end
    endfunction

    task run_case;
        input [7:0] t;
        input [7:0] p;
        input [7:0] tm;
        begin
            target = t;
            player = p;
            time_ds = tm;
            start = 1'b1;
            @(posedge clk);
            #1;
            start = 1'b0;
            wait (done);
            #1;
        end
    endtask

    initial begin
        $display("=== Teste score_calc (varredura completa) ===");
        rst = 1'b1;
        start = 1'b0;
        target = 8'd0;
        player = 8'd0;
        time_ds = 8'd0;
        repeat (3) @(posedge clk);
        #1;
        rst = 1'b0;
        repeat (2) @(posedge clk);

        // Varredura completa: target=90, player=90+err (err 0..45).
        for (e = 0; e <= 45; e = e + 1) begin
            for (td = 0; td <= 100; td = td + 1) begin
                run_case(8'd90, 8'd90 + e[7:0], td[7:0]);
                got = score;
                expect = ref_score(e, td);
                diff = got - expect;
                if (diff < 0) diff = -diff;

                if ((e == 0) && (td <= 10)) begin
                    if (got !== 1000) begin
                        $display("FALHA: err=0 t_ds=%0d -> score=%0d (esperado 1000)", td, got);
                        errors = errors + 1;
                    end
                end else if (diff > 1) begin
                    $display("FALHA: err=%0d t_ds=%0d -> score=%0d (modelo=%0d)",
                             e, td, got, expect);
                    errors = errors + 1;
                end
            end
        end

        // Erro acima de E_MAX -> zero.
        run_case(8'd90, 8'd136, 8'd0);
        if (score !== 16'd0) begin
            $display("FALHA: err=46 -> score=%0d (esperado 0)", score);
            errors = errors + 1;
        end

        // Suplemento (T=30 aceita 150) com err=0 -> 1000.
        run_case(8'd30, 8'd150, 8'd0);
        if (score !== 16'd1000) begin
            $display("FALHA: suplemento T=30/P=150 -> score=%0d (esperado 1000)", score);
            errors = errors + 1;
        end

        // Caso 1000 explicito.
        run_case(8'd77, 8'd77, 8'd10);
        if (score !== 16'd1000) begin
            $display("FALHA: caso 1000 -> score=%0d", score);
            errors = errors + 1;
        end

        if (errors == 0)
            $display("=== TODOS OS TESTES PASSARAM (%0d casos) ===", 46*101 + 3);
        else
            $display("=== %0d TESTE(S) FALHARAM ===", errors);

        $finish;
    end

endmodule
