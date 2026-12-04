// tb_angles_game_top.v
// Testbench para o top-level do ANGLE GAME (rtl/angles_game_top).
// Verilog-2001.

`timescale 1ns / 1ps

module tb_angles_game_top;

    reg         CLOCK_50;
    reg [1:0]   KEY;
    reg [9:0]   SW;
    wire [7:0]  HEX0, HEX1, HEX2, HEX3, HEX4, HEX5;
    wire [9:0]  LEDR;

    angles_game_top dut (
        .CLOCK_50(CLOCK_50),
        .KEY(KEY),
        .SW(SW),
        .HEX0(HEX0), .HEX1(HEX1), .HEX2(HEX2),
        .HEX3(HEX3), .HEX4(HEX4), .HEX5(HEX5),
        .LEDR(LEDR)
    );

    // Clock 50 MHz (período 20 ns)
    initial CLOCK_50 = 1'b0;
    always #10 CLOCK_50 = ~CLOCK_50;

    // Reset inicial + sequência de teste
    initial begin
        $dumpfile("angles_game_top.vcd");
        $dumpvars(0, tb_angles_game_top);

        // Reset: KEY[1]=0 -> rst=1
        KEY = 2'b00;
        SW  = 10'd0;
        #100;
        KEY = 2'b11;   // sair do reset (KEY[1]=1 -> rst=0)

        // Aguarda estabilização
        #500;

        // Transição IDLE -> SETUP (pressiona KEY[0])
        KEY = 2'b01;
        #100;
        KEY = 2'b11;
        #200;

        // SETUP: espera confirmacao do jogador (key0_rise) -> PLAY
        KEY = 2'b01;
        #100;
        KEY = 2'b11;
        #200;

        // PLAY: ajusta angulo do jogador via SW[0] (incrementa)
        SW = 10'b0000000001;
        #100;
        SW = 10'b0000000000;
        #1000;

        // Confirma escolha do jogador (PLAY -> RESULT)
        KEY = 2'b01;
        #100;
        KEY = 2'b11;
        #200;

        // Mostra resultado e reinicia (RESULT -> IDLE)
        KEY = 2'b01;
        #100;
        KEY = 2'b11;
        #200;

        // Nova rodada
        KEY = 2'b01;
        #100;
        KEY = 2'b11;
        #500;

        #2000;
        $finish;
    end

endmodule