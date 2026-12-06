// tb_adxl345_ctrl.v
// Testa adxl345_ctrl (+ mestre SPI + modelo) nas variantes 3 e 4 fios:
// init completa (DATA_FORMAT/BW_RATE/POWER_CTL conferidos no modelo),
// DEVID=0xE5 -> devid_ok, rajada DATAX..DATAZ com sinal, pulso sample_valid
// de 1 ciclo, e erro + recuperacao por retentativa com o sensor mudo.
// Imprime PASS ou FAIL (FAIL encerra com erro via $fatal para o Makefile).

`timescale 1ns / 1ps

module tb_adxl345_ctrl;

    reg clk;
    reg rst3, rst4;
    initial begin clk = 1'b0; forever #10 clk = ~clk; end

    integer errors;
    initial errors = 0;

    // ---------- 3 fios ----------
    wire signed [15:0] ax3, ay3, az3;
    wire sv3, init3, ok3, err3;
    wire [7:0] devid3;
    wire cs3, sclk3, sdiv3, oe3;
    wire sdio3;
    reg en3;
    assign sdio3 = oe3 ? sdiv3 : 1'bz;

    adxl345_ctrl #(.SPI_3WIRE(1), .POR_CYCLES(200), .POLL_CYCLES(3000),
                   .RETRY_CYCLES(4000), .TIMEOUT_CYCLES(20000), .WARMUP_CYCLES(200)) dut3 (
        .clk(clk), .rst(rst3), .devid_byte(devid3),
        .ax(ax3), .ay(ay3), .az(az3), .sample_valid(sv3),
        .init_done(init3), .devid_ok(ok3), .sensor_error(err3),
        .spi_cs_n(cs3), .spi_sclk(sclk3), .spi_sdi_val(sdiv3), .spi_sdi_oe(oe3),
        .spi_sdo_in(1'b0), .spi_sdio_in(sdio3)
    );

    adxl345_model mod3 (
        .cs_n(cs3), .sclk(sclk3), .mosi_in(sdio3), .miso_out(),
        .sdio(sdio3), .enable_resp(en3)
    );

    // ---------- 4 fios ----------
    wire signed [15:0] ax4, ay4, az4;
    wire sv4, init4, ok4, err4;
    wire [7:0] devid4;
    wire cs4, sclk4, sdiv4, oe4, miso4;
    reg en4;

    adxl345_ctrl #(.SPI_3WIRE(0), .POR_CYCLES(200), .POLL_CYCLES(3000),
                   .RETRY_CYCLES(4000), .TIMEOUT_CYCLES(20000), .WARMUP_CYCLES(200)) dut4 (
        .clk(clk), .rst(rst4), .devid_byte(devid4),
        .ax(ax4), .ay(ay4), .az(az4), .sample_valid(sv4),
        .init_done(init4), .devid_ok(ok4), .sensor_error(err4),
        .spi_cs_n(cs4), .spi_sclk(sclk4), .spi_sdi_val(sdiv4), .spi_sdi_oe(oe4),
        .spi_sdo_in(miso4), .spi_sdio_in(1'b0)
    );

    adxl345_model mod4 (
        .cs_n(cs4), .sclk(sclk4), .mosi_in(sdiv4), .miso_out(miso4),
        .sdio(), .enable_resp(en4)
    );

    // Captura de amostras no meio do pulso de sample_valid
    reg signed [15:0] capx3, capy3, capz3, capx4, capy4, capz4;
    integer nsamp3, nsamp4;
    reg prev_sv3, prev_sv4;
    initial begin
        capx3 = 0; capy3 = 0; capz3 = 0; capx4 = 0; capy4 = 0; capz4 = 0;
        nsamp3 = 0; nsamp4 = 0; prev_sv3 = 0; prev_sv4 = 0;
    end
    always @(negedge clk) begin
        if (sv3) begin
            if (prev_sv3) begin errors = errors + 1; $display("FALHA: sample_valid 3w com mais de 1 ciclo"); end
            capx3 = ax3; capy3 = ay3; capz3 = az3; nsamp3 = nsamp3 + 1;
        end
        prev_sv3 = sv3;
        if (sv4) begin
            if (prev_sv4) begin errors = errors + 1; $display("FALHA: sample_valid 4w com mais de 1 ciclo"); end
            capx4 = ax4; capy4 = ay4; capz4 = az4; nsamp4 = nsamp4 + 1;
        end
        prev_sv4 = sv4;
    end

    task check;
        input cond;
        input [8*44-1:0] msg;
        begin
            if (!cond) begin
                errors = errors + 1;
                $display("FALHA: %0s (tempo %0t)", msg, $time);
            end
        end
    endtask

    initial begin
        $display("=== tb_adxl345_ctrl (3 fios e 4 fios) ===");
        rst3 = 1'b1; rst4 = 1'b1; en3 = 1'b1; en4 = 1'b1;
        mod3.data_x = 16'sd256;  mod3.data_y = -16'sd128; mod3.data_z = 16'sd512;
        mod4.data_x = 16'sd256;  mod4.data_y = -16'sd128; mod4.data_z = 16'sd512;
        repeat (10) @(posedge clk);
        @(negedge clk) rst3 = 1'b0; rst4 = 1'b0;

        // Espera a init das duas variantes
        begin : wait_init
            integer n;
            n = 0;
            while (!(init3 && init4) && n < 200000) begin @(negedge clk); n = n + 1; end
            check(init3, "3w: init_done apos init");
            check(init4, "4w: init_done apos init");
        end
        check(ok3 === 1'b1 && devid3 === 8'hE5, "3w: devid_ok e DEVID=0xE5");
        check(ok4 === 1'b1 && devid4 === 8'hE5, "4w: devid_ok e DEVID=0xE5");
        check(err3 === 1'b0 && err4 === 1'b0, "sem sensor_error apos init");
        check(mod3.regmap[8'h31] === 8'h48, "3w: DATA_FORMAT=0x48 no modelo");
        check(mod4.regmap[8'h31] === 8'h08, "4w: DATA_FORMAT=0x08 no modelo");
        check(mod3.regmap[8'h2C] === 8'h0A && mod4.regmap[8'h2C] === 8'h0A, "BW_RATE=0x0A");
        check(mod3.regmap[8'h2D] === 8'h08 && mod4.regmap[8'h2D] === 8'h08, "POWER_CTL=0x08");

        // Espera amostras da rajada nas duas variantes
        begin : wait_samp
            integer n;
            n = 0;
            while ((nsamp3 < 2 || nsamp4 < 2) && n < 200000) begin @(negedge clk); n = n + 1; end
            check(nsamp3 >= 2, "3w: sample_valid repetido (~100Hz)");
            check(nsamp4 >= 2, "4w: sample_valid repetido (~100Hz)");
        end
        check(capx3 === 16'sd256 && capy3 === -16'sd128 && capz3 === 16'sd512, "3w: eixos da rajada (com sinal)");
        check(capx4 === 16'sd256 && capy4 === -16'sd128 && capz4 === 16'sd512, "4w: eixos da rajada (com sinal)");

        // Mudanca de dados no modelo aparece na proxima rajada
        mod4.data_x = -16'sd300; mod4.data_y = 16'sd700; mod4.data_z = 16'sd0;
        mod3.data_x = -16'sd300; mod3.data_y = 16'sd700; mod3.data_z = 16'sd0;
        begin : wait_samp2
            integer n, base3, base4;
            base3 = nsamp3; base4 = nsamp4; n = 0;
            while ((nsamp3 <= base3 || nsamp4 <= base4) && n < 100000) begin @(negedge clk); n = n + 1; end
        end
        repeat (5) @(negedge clk);
        check(capx3 === -16'sd300 && capy3 === 16'sd700 && capz3 === 16'sd0, "3w: rajada apos mudanca");
        check(capx4 === -16'sd300 && capy4 === 16'sd700 && capz4 === 16'sd0, "4w: rajada apos mudanca");

        // ===== Sensor mudo (4 fios): erro + retentativa + recuperacao =====
        en4 = 1'b0;
        @(negedge clk) rst4 = 1'b1;
        repeat (10) @(posedge clk);
        @(negedge clk) rst4 = 1'b0;
        begin : wait_err
            integer n;
            n = 0;
            while ((err4 !== 1'b1) && n < 200000) begin @(negedge clk); n = n + 1; end
            check(err4 === 1'b1, "4w mudo: sensor_error=1");
            check(init4 === 1'b0, "4w mudo: init_done=0");
        end
        en4 = 1'b1;
        begin : wait_rec
            integer n;
            n = 0;
            while ((init4 !== 1'b1) && n < 300000) begin @(negedge clk); n = n + 1; end
            check(init4 === 1'b1, "4w: recupera apos retentativa periodica");
            check(ok4 === 1'b1 && err4 === 1'b0, "4w: devid_ok apos recuperacao");
        end
        check(init3 === 1'b1 && err3 === 1'b0, "3w: nao afetado pelo caso 4w");

        if (errors == 0) begin
            $display("PASS");
        end else begin
            $display("FAIL (%0d erros)", errors);
            $fatal(1, "tb_adxl345_ctrl falhou");
        end
        $finish;
    end

endmodule
