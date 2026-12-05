// tb_angle_calc.v
// Testa angle_calc: varredura 0..180 graus (XY) contra a referencia $atan2
// do Icarus (tolerancia +-1 grau), casos nomeados 0/30/45/90/135/180,
// magnitude baixa (angle_valid=0 mantendo o ultimo valor), sw_rot90,
// sw_flip, selecao de eixos XZ/YZ e o atraso de angle_lag (~150 ms = 15
// amostras a ~100 Hz). Imprime PASS ou FAIL (via $fatal para o Makefile).

`timescale 1ns / 1ps

module tb_angle_calc;

    reg clk;
    reg rst;
    reg signed [15:0] ax, ay, az;
    reg sample_valid;
    reg [1:0] axis_sel;
    reg sw_rot90, sw_flip;
    wire [7:0] angle_live, angle_lag;
    wire angle_valid, angle_update;

    initial begin clk = 1'b0; forever #10 clk = ~clk; end

    angle_calc dut (
        .clk(clk), .rst(rst), .ax(ax), .ay(ay), .az(az),
        .sample_valid(sample_valid), .axis_sel(axis_sel),
        .sw_rot90(sw_rot90), .sw_flip(sw_flip),
        .angle_live(angle_live), .angle_lag(angle_lag),
        .angle_valid(angle_valid), .angle_update(angle_update)
    );

    integer errors;
    integer upd_cnt;
    reg [7:0] cap_live;
    initial begin errors = 0; upd_cnt = 0; cap_live = 8'd0; end

    always @(negedge clk) begin
        if (angle_update) begin
            upd_cnt  = upd_cnt + 1;
            cap_live = angle_live;
        end
    end

    real last_ref;
    real diff;
    integer last_x, last_y;

    task check;
        input cond;
        input [8*48-1:0] msg;
        begin
            if (!cond) begin
                errors = errors + 1;
                $display("FALHA: %0s (live=%0d lag=%0d valid=%0d t=%0t)", msg, angle_live, angle_lag, angle_valid, $time);
            end
        end
    endtask

    task feed;
        input signed [15:0] fx;
        input signed [15:0] fy;
        input signed [15:0] fz;
        input integer n;
        integer i;
        begin
            for (i = 0; i < n; i = i + 1) begin
                @(negedge clk); ax = fx; ay = fy; az = fz; sample_valid = 1'b1;
                @(negedge clk); sample_valid = 1'b0;
                repeat (30) @(posedge clk);
            end
        end
    endtask

    // Vetor unitario (256 contagens ~= 1 g) no plano XY no angulo dado;
    // az com valor lixo prova que XY nao usa o eixo Z.
    task feed_angle_xy;
        input integer deg;
        input integer n;
        real rad;
        begin
            rad   = deg * 3.14159265358979 / 180.0;
            last_x = $rtoi($cos(rad) * 256.0);
            last_y = $rtoi($sin(rad) * 256.0);
            last_ref = $atan2($itor(last_y), $itor(last_x)) * 180.0 / 3.14159265358979;
            if (last_ref < 0) last_ref = -last_ref;
            feed(last_x[15:0], last_y[15:0], 16'sd1234, n);
        end
    endtask

    task expect_live_near_ref;
        input [8*48-1:0] msg;
        begin
            diff = angle_live - last_ref;
            if (diff < 0) diff = -diff;
            if (!(diff <= 1.0)) begin
                errors = errors + 1;
                $display("FALHA: %0s live=%0d ref=%f", msg, angle_live, last_ref);
            end
            check(angle_valid === 1'b1, "angle_valid=1 em vetor valido");
        end
    endtask

    task do_reset;
        begin
            @(negedge clk); rst = 1'b1; sample_valid = 1'b0;
            ax = 0; ay = 0; az = 0;
            repeat (5) @(posedge clk);
            @(negedge clk); rst = 1'b0;
            upd_cnt = 0;
            repeat (5) @(posedge clk);
        end
    endtask

    integer deg;
    reg [7:0] saved_live;
    initial begin
        $display("=== tb_angle_calc ===");
        rst = 1'b0; ax = 0; ay = 0; az = 0; sample_valid = 1'b0;
        axis_sel = 2'b00; sw_rot90 = 1'b0; sw_flip = 1'b0;
        do_reset;

        // ---- Varredura 0..180 de 5 em 5 graus (XY) ----
        for (deg = 0; deg <= 180; deg = deg + 5) begin
            feed_angle_xy(deg, 20);
            expect_live_near_ref("varredura XY");
        end
        check(upd_cnt > 100, "angle_update pulsa a cada amostra valida");

        // ---- Casos nomeados 0, 30, 45, 90, 135, 180 ----
        feed_angle_xy(0, 20);   expect_live_near_ref("caso 0");
        feed_angle_xy(30, 20);  expect_live_near_ref("caso 30");
        check(angle_live >= 29 && angle_live <= 31, "caso 30 ~= 30");
        feed_angle_xy(45, 20);  expect_live_near_ref("caso 45");
        feed_angle_xy(90, 20);  expect_live_near_ref("caso 90");
        check(angle_live >= 89 && angle_live <= 91, "caso 90 ~= 90");
        feed_angle_xy(135, 20); expect_live_near_ref("caso 135");
        feed_angle_xy(180, 20); expect_live_near_ref("caso 180");
        check(angle_live >= 179 && angle_live <= 180, "caso 180 ~= 180");

        // ---- Regressao P5-C2: quadrante a<0, b<0 (atan2 em -90..-180) ----
        // Antes da correcao, prep_y devolvia sb e TODO o quadrante lia 135.
        feed(-16'sd252, -16'sd44, 16'sd0, 20);
        last_ref = $atan2(-44.0, -252.0) * 180.0 / 3.14159265358979;
        if (last_ref < 0) last_ref = -last_ref;
        expect_live_near_ref("QIII (-252,-44) ~= 170");
        feed(-16'sd16, -16'sd256, 16'sd0, 20);
        last_ref = $atan2(-256.0, -16.0) * 180.0 / 3.14159265358979;
        if (last_ref < 0) last_ref = -last_ref;
        expect_live_near_ref("QIII (-16,-256) ~= 94");
        feed(-16'sd255, -16'sd4, 16'sd0, 20);
        last_ref = $atan2(-4.0, -255.0) * 180.0 / 3.14159265358979;
        if (last_ref < 0) last_ref = -last_ref;
        expect_live_near_ref("QIII (-255,-4) ~= 179 (sem salto p/ 135)");
        feed_angle_xy(90, 20); expect_live_near_ref("volta QI/QII apos QIII");

        // ---- Magnitude baixa: valid=0 e mantem o ultimo valido ----
        feed_angle_xy(90, 20);
        saved_live = angle_live;
        // Vetor pequeno na MESMA direcao (90): a media mantem a direcao e
        // a magnitude cai abaixo do limiar; o ultimo valido deve ser mantido
        feed(16'sd0, 16'sd8, 16'sd0, 24);
        check(angle_valid === 1'b0, "magnitude baixa: angle_valid=0");
        check(angle_live === saved_live, "magnitude baixa: mantem ultimo valido");

        // ---- sw_rot90: (a,b)->(b,-a) ----
        sw_rot90 = 1'b1;
        feed_angle_xy(135, 20);
        last_ref = $atan2($itor(-last_x), $itor(last_y)) * 180.0 / 3.14159265358979;
        if (last_ref < 0) last_ref = -last_ref;
        expect_live_near_ref("sw_rot90 em 135 -> 45");
        feed_angle_xy(0, 20);
        last_ref = $atan2($itor(-last_x), $itor(last_y)) * 180.0 / 3.14159265358979;
        if (last_ref < 0) last_ref = -last_ref;
        expect_live_near_ref("sw_rot90 em 0 -> 90");
        sw_rot90 = 1'b0;

        // ---- sw_flip: theta -> 180-theta ----
        sw_flip = 1'b1;
        feed_angle_xy(30, 20);
        last_ref = 180.0 - last_ref;
        expect_live_near_ref("sw_flip em 30 -> 150");
        feed_angle_xy(135, 20);
        last_ref = 180.0 - last_ref;
        expect_live_near_ref("sw_flip em 135 -> 45");
        sw_flip = 1'b0;

        // ---- axis_sel XZ (ay e' lixo): a=ax, b=az, angulo 60 ----
        axis_sel = 2'b01;
        feed(16'sd128, 16'sd777, 16'sd222, 20);
        last_ref = $atan2(222.0, 128.0) * 180.0 / 3.14159265358979;
        expect_live_near_ref("eixo XZ em 60");

        // ---- axis_sel YZ (ax e' lixo): a=ay, b=az, angulo 120 ----
        axis_sel = 2'b10;
        feed(-16'sd128, -16'sd128, 16'sd222, 20);
        // (a,b)=(-128,222): atan2 ~= 120
        last_ref = $atan2(222.0, -128.0) * 180.0 / 3.14159265358979;
        expect_live_near_ref("eixo YZ em 120");
        axis_sel = 2'b00;

        // ---- angle_lag: 15 atualizacoes de atraso ----
        do_reset;
        feed_angle_xy(40, 40);
        check(angle_lag >= 39 && angle_lag <= 41, "lag apos assentar em 40");
        feed_angle_xy(140, 1);
        check(angle_lag >= 39 && angle_lag <= 41, "lag ainda em 40 logo apos virar p/ 140");
        feed_angle_xy(140, 40);
        check(angle_lag >= 139 && angle_lag <= 141, "lag alcanca 140 apos 15+ amostras");
        check(cap_live === angle_live, "captura em angle_update confere");

        if (errors == 0) begin
            $display("PASS");
        end else begin
            $display("FAIL (%0d erros)", errors);
            $fatal(1, "tb_angle_calc falhou");
        end
        $finish;
    end

endmodule
