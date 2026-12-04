// clk_tick_gen.v
// Gera pulsos de 1ms, 10ms e 1s a partir de 50 MHz.
// Verilog-2001.

module clk_tick_gen (
    input  wire clk,      // 50 MHz
    input  wire rst,      // reset síncrono
    output wire tick_1ms,
    output wire tick_10ms,
    output wire tick_1s
);

    reg [25:0] cnt_1ms;  // 50,000 ticks para 1ms
    reg [6:0]  cnt_10ms; // 10 ticks de 1ms para 10ms
    reg [9:0]  cnt_1s;   // 1,000 ticks de 1ms para 1s

    always @(posedge clk) begin
        if (rst) begin
            cnt_1ms  <= 26'd0;
            cnt_10ms <= 7'd0;
            cnt_1s   <= 10'd0;
        end else begin
            if (cnt_1ms == 26'd49999) begin
                cnt_1ms <= 26'd0;
                
                // Lógica de 10ms
                if (cnt_10ms == 7'd9) begin
                    cnt_10ms <= 7'd0;
                end else begin
                    cnt_10ms <= cnt_10ms + 1'b1;
                end

                // Lógica de 1s
                if (cnt_1s == 10'd999) begin
                    cnt_1s <= 10'd0;
                end else begin
                    cnt_1s <= cnt_1s + 1'b1;
                end
            end else begin
                cnt_1ms <= cnt_1ms + 1'b1;
            end
        end
    end

    assign tick_1ms  = (cnt_1ms == 26'd49999);
    assign tick_10ms = (cnt_1ms == 26'd49999) && (cnt_10ms == 7'd9);
    assign tick_1s   = (cnt_1ms == 26'd49999) && (cnt_1s == 10'd999);

endmodule
