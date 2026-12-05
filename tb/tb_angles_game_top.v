// tb_angles_game_top.v
// Testbench auto-verificavel do top-level do angles_game_top.
// Considera o debounce de ~20 ms e verifica transicoes do FSM e captura de score.
// Verilog-2001.

`timescale 1ns / 1ps

module tb_angles_game_top;

    reg         MAX10_CLK1_50;
    reg [1:0]   KEY;
    reg [9:0]   SW;
    wire [7:0]  HEX0, HEX1, HEX2, HEX3, HEX4, HEX5;
    wire [9:0]  LEDR;

    wire GSENSOR_CS_N;
    wire GSENSOR_SCLK;
    wire GSENSOR_SDI;
    wire GSENSOR_SDO;
    wire [2:1]  GSENSOR_INT;

    angles_game_top dut (
        .MAX10_CLK1_50(MAX10_CLK1_50),
        .KEY(KEY),
        .SW(SW),
        .HEX0(HEX0), .HEX1(HEX1), .HEX2(HEX2),
        .HEX3(HEX3), .HEX4(HEX4), .HEX5(HEX5),
        .LEDR(LEDR),
        .GSENSOR_CS_N(GSENSOR_CS_N),
        .GSENSOR_SCLK(GSENSOR_SCLK),
        .GSENSOR_SDI(GSENSOR_SDI),
        .GSENSOR_SDO(GSENSOR_SDO),
        .GSENSOR_INT(GSENSOR_INT)
    );

    localparam S_IDLE   = 2'd0;
    localparam S_PLAY   = 2'd1;
    localparam S_RESULT = 2'd2;

    localparam integer HOLD_NS   = 30000000; // 30 ms (> debounce 20 ms)
    localparam integer SETTLE_NS = 30000000; // 30 ms

    integer errors = 0;

    // Clock 50 MHz (periodo 20 ns)
    initial MAX10_CLK1_50 = 1'b0;
    always #10 MAX10_CLK1_50 = ~MAX10_CLK1_50;

    task check;
        input condition;
        input [255:0] msg;
        begin
            if (!condition) begin
                $display("FALHA: %0s", msg);
                errors = errors + 1;
            end else begin
                $display("OK   : %0s", msg);
            end
        end
    endtask

    // KEY[0] ativo baixo na placa; borda de subida (soltar) dispara
    task key0_press;
        begin
            KEY[0] = 1'b0;
            #HOLD_NS;
            KEY[0] = 1'b1;
            #SETTLE_NS;
        end
    endtask

    task sw0_pulse;
        begin
            SW[0] = 1'b1;
            #HOLD_NS;
            SW[0] = 1'b0;
            #SETTLE_NS;
        end
    endtask

    task sw1_pulse;
        begin
            SW[1] = 1'b1;
            #HOLD_NS;
            SW[1] = 1'b0;
            #SETTLE_NS;
        end
    endtask

    initial begin
        $dumpfile("angles_game_top.vcd");
        $dumpvars(0, tb_angles_game_top);

        // Reset: KEY[1]=0 (ativo baixo); KEY[0]=1 (solto)
        KEY = 2'b01;
        SW  = 10'd0;
        #100;
        KEY[1] = 1'b1;   // sair do reset
        #100000;

        check(dut.state == S_IDLE, "reset -> IDLE");
        check(dut.player_angle == 8'd90, "IDLE: player_angle=90");

        // IDLE -> PLAY
        key0_press;
        #2000;
        check(dut.state == S_PLAY, "KEY0: IDLE->PLAY");
        check(dut.target_angle <= 8'd180, "P_PLAY: target 0..180");
        check(dut.player_angle == 8'd90, "P_PLAY: player=90");
        check(dut.time_used == 4'd0, "P_PLAY: time_used=0");

        // SW[0] incrementa, SW[1] decrementa
        sw0_pulse;
        #2000;
        check(dut.player_angle == 8'd91, "SW0 incrementa angulo");
        sw1_pulse;
        #2000;
        check(dut.player_angle == 8'd90, "SW1 decrementa angulo");

        // Confirmar -> RESULT e capturar score
        key0_press;
        #2000;
        check(dut.state == S_RESULT, "KEY0: PLAY->RESULT");
        check(dut.score <= 16'd1000, "score 0..1000");
        check(dut.score == dut.score_calc_w, "score capturado == score_calc_w");

        // RESULT -> IDLE
        key0_press;
        #2000;
        check(dut.state == S_IDLE, "KEY0: RESULT->IDLE");

        if (errors == 0)
            $display("=== TODOS OS TESTES PASSARAM ===");
        else
            $display("=== %0d TESTE(S) FALHARAM ===", errors);

        $finish;
    end

endmodule
