// tb_bin2bcd.v
// Testbench do bin2bcd (conversao binario -> BCD).

`timescale 1ns / 1ps

module tb_bin2bcd;

    // Teste com WIDTH=8, DIGITS=3 (0..180)
    reg  [7:0] bin3;
    wire [11:0] bcd3;
    bin2bcd #(.WIDTH(8), .DIGITS(3)) u3 (
        .bin (bin3),
        .bcd (bcd3)
    );

    // Teste com WIDTH=16, DIGITS=4 (0..9999)
    reg  [15:0] bin4;
    wire [15:0] bcd4;
    bin2bcd #(.WIDTH(16), .DIGITS(4)) u4 (
        .bin (bin4),
        .bcd (bcd4)
    );

    integer errors = 0;

    task check3;
        input [7:0] v;
        input [11:0] exp;
        begin
            bin3 = v;
            #1;
            if (bcd3 !== exp) begin
                $display("FALHA 3-dig: %0d -> %0h (esp. %0h)", v, bcd3, exp);
                errors = errors + 1;
            end
        end
    endtask

    task check4;
        input [15:0] v;
        input [15:0] exp;
        begin
            bin4 = v;
            #1;
            if (bcd4 !== exp)
                errors = errors + 1;
        end
    endtask

    initial begin
        $display("=== Teste bin2bcd ===");

        // 3 digitos
        check3(8'd0,     12'h000);
        check3(8'd5,     12'h005);
        check3(8'd10,    12'h010);
        check3(8'd99,    12'h099);
        check3(8'd100,   12'h100);
        check3(8'd180,   12'h180);
        check3(8'd255,   12'h255);

        // 4 digitos
        check4(16'd0,     16'h0000);
        check4(16'd99,    16'h0099);
        check4(16'd999,   16'h0999);
        check4(16'd1000,  16'h1000);
        check4(16'd9999,  16'h9999);

        if (errors == 0)
            $display("=== TODOS OS TESTES PASSARAM ===");
        else
            $display("=== %0d TESTE(S) FALHARAM ===", errors);

        $finish;
    end

endmodule