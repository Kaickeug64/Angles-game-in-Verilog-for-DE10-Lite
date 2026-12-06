// adxl345_ctrl.v
// Controlador do ADXL345 via SPI (com adxl345_spi_master): inicializa o sensor,
// verifica o DEVID e le os 3 eixos em rajada a ~100 Hz.
// Sequencia de init (a escrita em DATA_FORMAT vem primeiro porque o bit SPI
// seleciona 3 fios: sem ela o chip esta em 4 fios no power-on e a resposta
// nao sairia em SDIO — a demo da Terasic tambem seta esse bit antes de ler):
//   1. DATA_FORMAT (0x31) = full-res +-2g (0x08); em 3 fios soma o bit SPI D6 (0x48)
//   2. Leitura de DEVID (0x00), esperado 0xE5 -> devid_ok
//   3. BW_RATE (0x2C) = 0x0A (100 Hz)
//   4. POWER_CTL (0x2D) = 0x08 (modo medir)
// Depois: rajada de 6 bytes de DATAX0..DATAZ1 (0xF2) a cada ~10 ms.
// Erro: DEVID != 0xE5 ou timeout de transacao (watchdog + abort no mestre SPI)
// -> sensor_error=1, init_done=0, e a init e' refeita apos RETRY_CYCLES.
// Saidas conforme docs/CONTRATO.md sec.4 (+ devid_byte para o top de teste).
// Verilog-2001, reset sincrono ativo em alto, sem latches.

module adxl345_ctrl #(
    parameter SPI_3WIRE      = 1,
    parameter POR_CYCLES     = 500000,    // espera pos-reset antes da 1a transacao
    parameter POLL_CYCLES    = 500000,    // intervalo entre rajadas (~100 Hz)
    parameter RETRY_CYCLES   = 5000000,   // espera entre retentativas de init
    parameter TIMEOUT_CYCLES = 100000,    // watchdog por transacao SPI
    parameter WARMUP_CYCLES  = 600000,   // espera pos-POWER_CTL antes da 1a leitura (~11,1 ms @ 100 Hz)
    parameter SPI_HALF_CYCLES = 13        // meio-periodo do SCLK (13 -> 1,92 MHz)
)(
    input  wire              clk,         // 50 MHz
    input  wire              rst,         // reset sincrono ativo em alto
    output reg  [7:0]        devid_byte,  // ultimo DEVID lido
    output reg  signed [15:0] ax, ay, az, // eixos (signed 16)
    output reg               sample_valid,// pulso de 1 ciclo por leitura nova
    output reg               init_done,
    output reg               devid_ok,
    output reg               sensor_error,
    // Pinos SPI para o top (SDI/SDIO resolvidos no top)
    output wire              spi_cs_n,
    output wire              spi_sclk,
    output wire              spi_sdi_val,
    output wire              spi_sdi_oe,
    input  wire              spi_sdo_in,
    input  wire              spi_sdio_in
);

    localparam ST_POR    = 3'd0;
    localparam ST_ISSUE  = 3'd1;
    localparam ST_WAIT   = 3'd2;
    localparam ST_POLL   = 3'd3;
    localparam ST_RETRY  = 3'd4;

    // Passos da sequencia (valores de step)
    localparam STEP_DF    = 3'd0;
    localparam STEP_DEVID = 3'd1;
    localparam STEP_BW    = 3'd2;
    localparam STEP_PWR   = 3'd3;
    localparam STEP_BURST = 3'd4;
    localparam STEP_WARM  = 3'd5; // espera wake-up pos-POWER_CTL antes da 1a leitura

    reg [2:0]  state;
    reg [2:0]  step;
    reg [22:0] wait_cnt;

    reg        spi_start_r, spi_abort_r;
    reg [7:0]  spi_cmd_r, spi_wr_r;
    reg [2:0]  spi_txlen_r, spi_rxlen_r;
    wire       spi_busy, spi_done;
    wire [47:0] spi_rx;

    adxl345_spi_master #(.SPI_3WIRE(SPI_3WIRE), .HALF_CYCLES(SPI_HALF_CYCLES)) u_spi (
        .clk(clk), .rst(rst), .start(spi_start_r), .abort(spi_abort_r),
        .cmd_byte(spi_cmd_r), .wr_data(spi_wr_r),
        .tx_len(spi_txlen_r), .rx_len(spi_rxlen_r),
        .busy(spi_busy), .done(spi_done),
        .cs_n(spi_cs_n), .sclk(spi_sclk),
        .sdi_val(spi_sdi_val), .sdi_oe(spi_sdi_oe),
        .sdo_in(spi_sdo_in), .sdio_in(spi_sdio_in),
        .rx_data(spi_rx)
    );

    // Valor de DATA_FORMAT por variante (bit SPI=1 somente em 3 fios)
    wire [7:0] df_value = (SPI_3WIRE != 0) ? 8'h48 : 8'h08;

    always @(posedge clk) begin
        if (rst) begin
            state        <= ST_POR;
            step         <= STEP_DF;
            wait_cnt     <= 23'd0;
            spi_start_r  <= 1'b0;
            spi_abort_r  <= 1'b0;
            spi_cmd_r    <= 8'd0;
            spi_wr_r     <= 8'd0;
            spi_txlen_r  <= 3'd0;
            spi_rxlen_r  <= 3'd0;
            devid_byte   <= 8'd0;
            ax           <= 16'sd0;
            ay           <= 16'sd0;
            az           <= 16'sd0;
            sample_valid <= 1'b0;
            init_done    <= 1'b0;
            devid_ok     <= 1'b0;
            sensor_error <= 1'b0;
        end else begin
            sample_valid <= 1'b0;
            spi_start_r  <= 1'b0;
            spi_abort_r  <= 1'b0;
            case (state)
                ST_POR: begin
                    if (wait_cnt >= (POR_CYCLES - 1)) begin
                        wait_cnt <= 23'd0;
                        step     <= STEP_DF;
                        state    <= ST_ISSUE;
                    end else begin
                        wait_cnt <= wait_cnt + 1'b1;
                    end
                end

                ST_ISSUE: begin
                    // Monta a transacao do passo corrente e dispara o mestre
                    case (step)
                        STEP_DF: begin
                            spi_cmd_r   <= 8'h31;
                            spi_wr_r    <= df_value;
                            spi_txlen_r <= 3'd2;
                            spi_rxlen_r <= 3'd0;
                        end
                        STEP_DEVID: begin
                            spi_cmd_r   <= 8'h80;
                            spi_wr_r    <= 8'd0;
                            spi_txlen_r <= 3'd1;
                            spi_rxlen_r <= 3'd1;
                        end
                        STEP_BW: begin
                            spi_cmd_r   <= 8'h2C;
                            spi_wr_r    <= 8'h0A;
                            spi_txlen_r <= 3'd2;
                            spi_rxlen_r <= 3'd0;
                        end
                        STEP_PWR: begin
                            spi_cmd_r   <= 8'h2D;
                            spi_wr_r    <= 8'h08;
                            spi_txlen_r <= 3'd2;
                            spi_rxlen_r <= 3'd0;
                        end
                        default: begin // STEP_BURST: MB=1 a partir de DATAX0
                            spi_cmd_r   <= 8'hF2;
                            spi_wr_r    <= 8'd0;
                            spi_txlen_r <= 3'd1;
                            spi_rxlen_r <= 3'd6;
                        end
                    endcase
                    spi_start_r <= 1'b1;
                    wait_cnt    <= 23'd0;
                    state       <= ST_WAIT;
                end

                ST_WAIT: begin
                    if (step == STEP_WARM) begin
                        // Datasheet: apos entrar em measurement o sensor leva ~11,1 ms
                        // (tau + 1,1 ms, tau = 10 ms @ 100 Hz) para a 1a leitura ser valida.
                        if (wait_cnt >= (WARMUP_CYCLES - 1)) begin
                            wait_cnt <= 23'd0;
                            step     <= STEP_BURST;
                            state    <= ST_ISSUE;
                        end else begin
                            wait_cnt <= wait_cnt + 1'b1;
                        end
                    end else if (spi_done) begin
                        wait_cnt <= 23'd0;
                        case (step)
                            STEP_DF: begin
                                step  <= STEP_DEVID;
                                state <= ST_ISSUE;
                            end
                            STEP_DEVID: begin
                                devid_byte <= spi_rx[7:0];
                                if (spi_rx[7:0] === 8'hE5) begin
                                    devid_ok <= 1'b1;
                                    step     <= STEP_BW;
                                    state    <= ST_ISSUE;
                                end else begin
                                    devid_ok     <= 1'b0;
                                    sensor_error <= 1'b1;
                                    state        <= ST_RETRY;
                                end
                            end
                            STEP_BW: begin
                                step  <= STEP_PWR;
                                state <= ST_ISSUE;
                            end
                            STEP_PWR: begin
                                init_done    <= 1'b1;
                                sensor_error <= 1'b0;
                                step         <= STEP_WARM;
                                state        <= ST_WAIT;
                            end
                            default: begin // rajada concluida
                                ax           <= spi_rx[15:0];
                                ay           <= spi_rx[31:16];
                                az           <= spi_rx[47:32];
                                sample_valid <= 1'b1;
                                state        <= ST_POLL;
                            end
                        endcase
                    end else if (wait_cnt >= (TIMEOUT_CYCLES - 1)) begin
                        // Watchdog: sensor nao respondeu -> aborta e retenta a init
                        spi_abort_r  <= 1'b1;
                        wait_cnt     <= 23'd0;
                        init_done    <= 1'b0;
                        sensor_error <= 1'b1;
                        state        <= ST_RETRY;
                    end else begin
                        wait_cnt <= wait_cnt + 1'b1;
                    end
                end

                ST_POLL: begin
                    if (wait_cnt >= (POLL_CYCLES - 1)) begin
                        wait_cnt <= 23'd0;
                        step     <= STEP_BURST;
                        state    <= ST_ISSUE;
                    end else begin
                        wait_cnt <= wait_cnt + 1'b1;
                    end
                end

                ST_RETRY: begin
                    if (wait_cnt >= (RETRY_CYCLES - 1)) begin
                        wait_cnt  <= 23'd0;
                        devid_ok  <= 1'b0;
                        step      <= STEP_DF;
                        state     <= ST_ISSUE;
                    end else begin
                        wait_cnt <= wait_cnt + 1'b1;
                    end
                end

                default: begin
                    state    <= ST_POR;
                    wait_cnt <= 23'd0;
                end
            endcase
        end
    end

endmodule
