// tb_adxl345_spi.v
// Testa adxl345_spi_master + modelo comportamental do ADXL345 nos modos
// 4 fios (MOSI/MISO) e 3 fios (SDIO bidirecional, apos DATA_FORMAT.SPI=1).
// Verifica: escrita/leitura de registrador, DEVID=0xE5, rajada de 6 bytes,
// SCLK <= 2 MHz e em repouso alto, CS alto em repouso, alta impedancia do
// SDI na recepcao em 3 fios, e abort de transacao.
// Imprime PASS ou FAIL (FAIL encerra com erro via $fatal para o Makefile).

`timescale 1ns / 1ps

module tb_adxl345_spi;

    reg clk;
    reg rst;
    initial begin clk = 1'b0; forever #10 clk = ~clk; end

    integer errors;
    initial errors = 0;

    // ---------- DUT 4 fios ----------
    reg         start4, abort4;
    reg  [7:0]  cmd4, wr4;
    reg  [2:0]  txlen4, rxlen4;
    wire        busy4, done4, cs4, sclk4, sdi4_val, sdi4_oe;
    wire [47:0] rx4;
    wire        miso4;
    reg         en4;

    adxl345_spi_master #(.SPI_3WIRE(0)) dut4 (
        .clk(clk), .rst(rst), .start(start4), .abort(abort4),
        .cmd_byte(cmd4), .wr_data(wr4), .tx_len(txlen4), .rx_len(rxlen4),
        .busy(busy4), .done(done4), .cs_n(cs4), .sclk(sclk4),
        .sdi_val(sdi4_val), .sdi_oe(sdi4_oe),
        .sdo_in(miso4), .sdio_in(1'b0), .rx_data(rx4)
    );

    adxl345_model mod4 (
        .cs_n(cs4), .sclk(sclk4), .mosi_in(sdi4_val),
        .miso_out(miso4), .sdio(), .enable_resp(en4)
    );

    // ---------- DUT 3 fios ----------
    reg         start3, abort3;
    reg  [7:0]  cmd3, wr3;
    reg  [2:0]  txlen3, rxlen3;
    wire        busy3, done3, cs3, sclk3, sdi3_val, sdi3_oe;
    wire [47:0] rx3;
    wire        sdio3;
    reg         en3;
    reg         saw_oe_low3;

    assign sdio3 = sdi3_oe ? sdi3_val : 1'bz;

    adxl345_spi_master #(.SPI_3WIRE(1)) dut3 (
        .clk(clk), .rst(rst), .start(start3), .abort(abort3),
        .cmd_byte(cmd3), .wr_data(wr3), .tx_len(txlen3), .rx_len(rxlen3),
        .busy(busy3), .done(done3), .cs_n(cs3), .sclk(sclk3),
        .sdi_val(sdi3_val), .sdi_oe(sdi3_oe),
        .sdo_in(1'b0), .sdio_in(sdio3), .rx_data(rx3)
    );

    adxl345_model mod3 (
        .cs_n(cs3), .sclk(sclk3), .mosi_in(sdio3),
        .miso_out(), .sdio(sdio3), .enable_resp(en3)
    );

    // Observa se o mestre libera o SDI (oe=0) durante a recepcao em 3 fios
    always @(negedge sclk3) begin
        if (!cs3 && !dut3.tx_phase)
            saw_oe_low3 = 1'b1;
    end

    // ---------- Medicao do periodo do SCLK (4 fios) ----------
    reg [31:0] t_prev, t_per;
    always @(posedge sclk4) begin
        t_per  = $time - t_prev;
        t_prev = $time;
    end

    task check;
        input cond;
        input [8*40-1:0] msg;
        begin
            if (!cond) begin
                errors = errors + 1;
                $display("FALHA: %0s (tempo %0t)", msg, $time);
            end
        end
    endtask

    task wait_done4;
        integer n;
        begin
            n = 0;
            while (!done4 && n < 20000) begin @(posedge clk); n = n + 1; end
            check(done4, "4w: timeout esperando done");
        end
    endtask

    task wait_done3;
        integer n;
        begin
            n = 0;
            while (!done3 && n < 20000) begin @(posedge clk); n = n + 1; end
            check(done3, "3w: timeout esperando done");
        end
    endtask

    initial begin
        $display("=== tb_adxl345_spi (4 fios e 3 fios) ===");
        rst = 1'b1; start4 = 0; abort4 = 0; start3 = 0; abort3 = 0;
        cmd4 = 0; wr4 = 0; txlen4 = 0; rxlen4 = 0;
        cmd3 = 0; wr3 = 0; txlen3 = 0; rxlen3 = 0;
        en4 = 1'b1; en3 = 1'b1; saw_oe_low3 = 1'b0;
        t_prev = 0; t_per = 0;
        mod4.data_x = 16'sh1234; mod4.data_y = 16'shFEDC; mod4.data_z = 16'sh00FF;
        mod3.data_x = 16'sh1234; mod3.data_y = 16'shFEDC; mod3.data_z = 16'sh00FF;
        repeat (5) @(posedge clk);
        @(negedge clk) rst = 1'b0;
        repeat (5) @(posedge clk);
        check(sclk4 === 1'b1 && cs4 === 1'b1, "4w: SCLK/CS em repouso alto");
        check(sclk3 === 1'b1 && cs3 === 1'b1, "3w: SCLK/CS em repouso alto");
        check(sdi3_oe === 1'b0, "3w: SDI em alta impedancia em repouso");

        // ===== 4 FIOS =====
        // Escreve DATA_FORMAT=0x08 (full-res +-2g, 4 fios)
        @(negedge clk); cmd4 = 8'h31; wr4 = 8'h08; txlen4 = 3'd2; rxlen4 = 3'd0; start4 = 1'b1;
        @(negedge clk); start4 = 1'b0;
        wait_done4;
        check(mod4.regmap[8'h31] === 8'h08, "4w: DATA_FORMAT gravado no modelo");
        check(t_per >= 500 && t_per <= 600, "4w: periodo SCLK ~520ns (<=2MHz)");

        // Leitura de DEVID
        @(negedge clk); cmd4 = 8'h80; txlen4 = 3'd1; rxlen4 = 3'd1; start4 = 1'b1;
        @(negedge clk); start4 = 1'b0;
        wait_done4;
        check(rx4[7:0] === 8'hE5, "4w: DEVID == 0xE5");

        // Escrita BW_RATE e leitura de volta
        @(negedge clk); cmd4 = 8'h2C; wr4 = 8'h0A; txlen4 = 3'd2; rxlen4 = 3'd0; start4 = 1'b1;
        @(negedge clk); start4 = 1'b0;
        wait_done4;
        @(negedge clk); cmd4 = 8'hAC; txlen4 = 3'd1; rxlen4 = 3'd1; start4 = 1'b1;
        @(negedge clk); start4 = 1'b0;
        wait_done4;
        check(rx4[7:0] === 8'h0A, "4w: BW_RATE lido de volta == 0x0A");

        // Rajada de 6 bytes a partir de DATAX0 (MB=1)
        @(negedge clk); cmd4 = 8'hF2; txlen4 = 3'd1; rxlen4 = 3'd6; start4 = 1'b1; saw_oe_low3 = 1'b0;
        @(negedge clk); start4 = 1'b0;
        wait_done4;
        check(rx4[7:0]   === 8'h34 && rx4[15:8]  === 8'h12, "4w: rajada DATAX");
        check(rx4[23:16] === 8'hDC && rx4[31:24] === 8'hFE, "4w: rajada DATAY");
        check(rx4[39:32] === 8'hFF && rx4[47:40] === 8'h00, "4w: rajada DATAZ");
        check(sdi4_oe === 1'b1, "4w: SDI (MOSI) dirigido apos transacao");

        // ===== 3 FIOS =====
        // Primeiro escreve DATA_FORMAT=0x48 (SPI=D6=1 entra em 3 fios) via SDI
        @(negedge clk); cmd3 = 8'h31; wr3 = 8'h48; txlen3 = 3'd2; rxlen3 = 3'd0; start3 = 1'b1;
        @(negedge clk); start3 = 1'b0;
        wait_done3;
        check(mod3.regmap[8'h31] === 8'h48, "3w: DATA_FORMAT gravado no modelo");
        check(mod3.mode3_cur === 1'b1, "3w: modelo comutou para 3 fios");

        @(negedge clk); cmd3 = 8'h80; txlen3 = 3'd1; rxlen3 = 3'd1; start3 = 1'b1;
        @(negedge clk); start3 = 1'b0;
        wait_done3;
        check(rx3[7:0] === 8'hE5, "3w: DEVID == 0xE5 via SDIO");
        check(saw_oe_low3 === 1'b1, "3w: SDI liberado (oe=0) na recepcao");

        @(negedge clk); cmd3 = 8'hF2; txlen3 = 3'd1; rxlen3 = 3'd6; start3 = 1'b1;
        @(negedge clk); start3 = 1'b0;
        wait_done3;
        check(rx3[7:0]   === 8'h34 && rx3[15:8]  === 8'h12, "3w: rajada DATAX");
        check(rx3[23:16] === 8'hDC && rx3[31:24] === 8'hFE, "3w: rajada DATAY");
        check(rx3[39:32] === 8'hFF && rx3[47:40] === 8'h00, "3w: rajada DATAZ");

        // ===== ABORT =====
        @(negedge clk); cmd3 = 8'hF2; txlen3 = 3'd1; rxlen3 = 3'd6; start3 = 1'b1;
        @(negedge clk); start3 = 1'b0;
        repeat (100) @(posedge clk);
        check(busy3 === 1'b1, "abort: ocupado antes do abort");
        @(negedge clk) abort3 = 1'b1;
        @(negedge clk) abort3 = 1'b0;
        repeat (5) @(posedge clk);
        check(busy3 === 1'b0 && cs3 === 1'b1 && sclk3 === 1'b1, "abort: volta ao repouso (CS/SCLK altos)");
        check(done3 === 1'b0, "abort: done nao pulse");

        // ===== SEM RESPOSTA (modelo mudo): DEVID nao confere =====
        en4 = 1'b0;
        @(negedge clk); cmd4 = 8'h80; txlen4 = 3'd1; rxlen4 = 3'd1; start4 = 1'b1;
        @(negedge clk); start4 = 1'b0;
        wait_done4;
        check(rx4[7:0] !== 8'hE5, "4w mudo: DEVID nao confere (caminho de erro)");
        en4 = 1'b1;

        if (errors == 0) begin
            $display("PASS");
        end else begin
            $display("FAIL (%0d erros)", errors);
            $fatal(1, "tb_adxl345_spi falhou");
        end
        $finish;
    end

endmodule
