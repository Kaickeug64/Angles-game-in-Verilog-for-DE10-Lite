// clk_tick_gen.v
// Gera pulsos de 1 ms, 10 ms, 100 ms e 1 s a partir do clock do sistema.
// Os divisores sao localparam e derivados de CLK_FREQ_HZ.
// Verilog-2001.

module clk_tick_gen #(
    parameter integer CLK_FREQ_HZ = 50000000
)(
    input  wire clk,
    input  wire rst,           // reset sincrono
    input  wire resync,        // 1 = zera a fase de todos os divisores neste edge
    output wire tick_1ms,
    output wire tick_10ms,
    output wire tick_100ms,
    output wire tick_1s
);

    localparam integer CLK_PER_MS  = CLK_FREQ_HZ / 1000;
    localparam integer MS_PER_10MS = 10;
    localparam integer MS_PER_100MS = 100;
    localparam integer MS_PER_1S   = 1000;

    localparam [31:0] CNT_1MS_MAX   = CLK_PER_MS - 1;
    localparam [31:0] CNT_10MS_MAX  = (MS_PER_10MS  / 1) - 1;
    localparam [31:0] CNT_100MS_MAX = (MS_PER_100MS / MS_PER_10MS) - 1;
    localparam [31:0] CNT_1S_MAX    = (MS_PER_1S    / MS_PER_100MS) - 1;

    localparam CW_1MS   = (CNT_1MS_MAX   < 1) ? 1 : $clog2(CNT_1MS_MAX   + 1);
    localparam CW_10MS  = (CNT_10MS_MAX  < 1) ? 1 : $clog2(CNT_10MS_MAX  + 1);
    localparam CW_100MS = (CNT_100MS_MAX < 1) ? 1 : $clog2(CNT_100MS_MAX + 1);
    localparam CW_1S    = (CNT_1S_MAX    < 1) ? 1 : $clog2(CNT_1S_MAX    + 1);

    reg [CW_1MS-1:0]   cnt_1ms;
    reg [CW_10MS-1:0]  cnt_10ms;
    reg [CW_100MS-1:0] cnt_100ms;
    reg [CW_1S-1:0]    cnt_1s;

    wire ms_tick  = (cnt_1ms   == CNT_1MS_MAX[CW_1MS-1:0]);
    wire t10_tick = ms_tick    && (cnt_10ms  == CNT_10MS_MAX[CW_10MS-1:0]);
    wire t100_tick = t10_tick  && (cnt_100ms == CNT_100MS_MAX[CW_100MS-1:0]);
    wire t1s_tick  = t100_tick && (cnt_1s    == CNT_1S_MAX[CW_1S-1:0]);

    always @(posedge clk) begin
        if (rst || resync) begin
            cnt_1ms   <= {CW_1MS{1'b0}};
            cnt_10ms  <= {CW_10MS{1'b0}};
            cnt_100ms <= {CW_100MS{1'b0}};
            cnt_1s    <= {CW_1S{1'b0}};
        end else begin
            if (ms_tick) begin
                cnt_1ms <= {CW_1MS{1'b0}};
                if (t10_tick) begin
                    cnt_10ms <= {CW_10MS{1'b0}};
                    if (t100_tick) begin
                        cnt_100ms <= {CW_100MS{1'b0}};
                        if (t1s_tick)
                            cnt_1s <= {CW_1S{1'b0}};
                        else
                            cnt_1s <= cnt_1s + 1'b1;
                    end else begin
                        cnt_100ms <= cnt_100ms + 1'b1;
                    end
                end else begin
                    cnt_10ms <= cnt_10ms + 1'b1;
                end
            end else begin
                cnt_1ms <= cnt_1ms + 1'b1;
            end
        end
    end

    // Pulsos de 1 ciclo. tick_10ms/100ms/1s ocorrem em um ciclo de tick_1ms.
    assign tick_1ms   = ms_tick;
    assign tick_10ms  = t10_tick;
    assign tick_100ms = t100_tick;
    assign tick_1s    = t1s_tick;

endmodule
