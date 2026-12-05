// angle_calc.v
// Media movel de 16 amostras por eixo + selecao do par de eixos + CORDIC
// vectoring iterativo (12 iteracoes, 1 por ciclo) para atan2, dobrado para
// 0..180 graus inteiros. Buffer circular de saida atrasada (angle_lag).
// Entradas de controle: axis_sel (00=XY, 01=XZ, 10=YZ, 11=XY reservado),
// sw_rot90 (usa (b,-a) no lugar de (a,b)) e sw_flip (angulo vira 180-theta),
// cf. docs/CONTRATO.md (SW[8:7], SW[5], SW[6]) e docs/EIXOS.md.
// angle_valid=1 sse a magnitude media no plano >= MAG_MIN (em contagens do
// sensor; ~0,5 g a 256 contagens/g), senao angle_live mantem o ultimo
// valor valido e angle_update nao pulsa. angle_update pulsa 1 ciclo quando
// angle_live recebe um valor valido novo. angle_lag e' o valor de
// LAG_SAMPLES atualizacoes atras (LAG_MS=150 ms a 100 Hz de amostras = 15).
// Verilog-2001, reset sincrono ativo em alto, sem latches.

module angle_calc (
    input  wire              clk,          // 50 MHz
    input  wire              rst,          // reset sincrono ativo em alto
    input  wire signed [15:0] ax, ay, az,  // amostras do acelerometro
    input  wire              sample_valid, // pulso de 1 ciclo por amostra nova
    input  wire [1:0]        axis_sel,     // 00=XY, 01=XZ, 10=YZ
    input  wire              sw_rot90,     // 1: usa (b,-a) em vez de (a,b)
    input  wire              sw_flip,      // 1: angulo final vira 180-theta
    output reg  [7:0]        angle_live,   // 0..180 graus
    output reg  [7:0]        angle_lag,    // valor de LAG_MS atras
    output reg               angle_valid,  // magnitude no plano >= limiar
    output reg               angle_update  // pulso: angle_live atualizado
);

    localparam MA_N         = 16;    // amostras da media movel
    localparam FRAC_BITS    = 8;     // bits fracionarios internos (graus e XY)
    localparam MAG_MIN      = 128;   // contagens (~0,5 g); quadrado comparado
    localparam LAG_MS       = 150;   // atraso desejado de angle_lag
    localparam SAMPLE_HZ    = 100;   // taxa de amostragem do sensor (~100 Hz)
    localparam LAG_SAMPLES  = (LAG_MS * SAMPLE_HZ) / 1000;  // 15 amostras
    localparam CORDIC_ITERS = 12;

    // ---------------- Media movel (historico dos 3 eixos) ----------------
    reg signed [15:0] hist_x [0:MA_N-1];
    reg signed [15:0] hist_y [0:MA_N-1];
    reg signed [15:0] hist_z [0:MA_N-1];
    reg signed [20:0] sum_x, sum_y, sum_z;
    reg [3:0]         wr_ptr;

    wire signed [20:0] sum_x_next = sum_x - hist_x[wr_ptr] + ax;
    wire signed [20:0] sum_y_next = sum_y - hist_y[wr_ptr] + ay;
    wire signed [20:0] sum_z_next = sum_z - hist_z[wr_ptr] + az;

    // Par de eixos selecionado (somado) e media apos esta amostra
    wire signed [20:0] sel_a_sum = (axis_sel == 2'b01) ? sum_x_next :
                                   (axis_sel == 2'b10) ? sum_y_next : sum_x_next;
    wire signed [20:0] sel_b_sum = ((axis_sel == 2'b01) || (axis_sel == 2'b10)) ? sum_z_next
                                                                                 : sum_y_next;
    wire signed [20:0] avg_a_next = sel_a_sum >>> 4;
    wire signed [20:0] avg_b_next = sel_b_sum >>> 4;

    // Rotacao opcional de 90 graus do par: (a,b) -> (b,-a)
    wire signed [20:0] rot_a_next = sw_rot90 ? avg_b_next : avg_a_next;
    wire signed [20:0] rot_b_next = sw_rot90 ? -avg_a_next : avg_b_next;

    // Magnitude no plano (compara o quadrado, sem raiz)
    reg [63:0] mag2_next;
    reg        mag_ok_next;
    always @(*) begin
        mag2_next   = avg_a_next * avg_a_next + avg_b_next * avg_b_next;
        mag_ok_next = (mag2_next >= (MAG_MIN * MAG_MIN));
    end

    // ---------------- CORDIC vectoring ----------------
    // z em graus * 256; x,y escalados por 2^FRAC_BITS
    function signed [31:0] atan_deg256;
        input [3:0] idx;
        begin
            case (idx)
                4'd0:  atan_deg256 = 32'sd11520; // atan(1)
                4'd1:  atan_deg256 = 32'sd6801;  // atan(1/2)
                4'd2:  atan_deg256 = 32'sd3593;  // atan(1/4)
                4'd3:  atan_deg256 = 32'sd1824;  // atan(1/8)
                4'd4:  atan_deg256 = 32'sd916;   // atan(1/16)
                4'd5:  atan_deg256 = 32'sd458;   // atan(1/32)
                4'd6:  atan_deg256 = 32'sd229;   // atan(1/64)
                4'd7:  atan_deg256 = 32'sd115;   // atan(1/128)
                4'd8:  atan_deg256 = 32'sd57;    // atan(1/256)
                4'd9:  atan_deg256 = 32'sd29;    // atan(1/512)
                4'd10: atan_deg256 = 32'sd14;    // atan(1/1024)
                default: atan_deg256 = 32'sd7;   // atan(1/2048)
            endcase
        end
    endfunction

    // Pre-rotacao para o semiplano direito (x>=0): se x<0 gira +-90 graus
    function signed [31:0] prep_x;
        input signed [20:0] ca;
        input signed [20:0] cb;
        reg signed [31:0] sa, sb;
        begin
            sa = ca <<< FRAC_BITS;
            sb = cb <<< FRAC_BITS;
            if (sa < 0) prep_x = (sb >= 0) ? sb : -sb;
            else        prep_x = sa;
        end
    endfunction

    function signed [31:0] prep_y;
        input signed [20:0] ca;
        input signed [20:0] cb;
        reg signed [31:0] sa, sb;
        begin
            sa = ca <<< FRAC_BITS;
            sb = cb <<< FRAC_BITS;
            if (sa < 0) prep_y = (sb >= 0) ? -sa : sb;
            else        prep_y = sb;
        end
    endfunction

    function signed [31:0] prep_z;
        input signed [20:0] ca;
        input signed [20:0] cb;
        reg signed [31:0] sa, sb;
        begin
            sa = ca <<< FRAC_BITS;
            sb = cb <<< FRAC_BITS;
            if (sa < 0) prep_z = (sb >= 0) ? 32'sd23040 : -32'sd23040; // +-90 graus
            else        prep_z = 32'sd0;
        end
    endfunction

    reg signed [31:0] cord_x, cord_y, cord_z;
    reg [3:0]         cord_i;
    reg               cord_busy;
    reg               lat_mag_ok, lat_flip;
    reg               pend_flag, pend_mag_ok, pend_flip;
    reg signed [20:0] pend_a, pend_b;

    wire signed [31:0] atan_i    = atan_deg256(cord_i);
    wire signed [31:0] it_x_next = (cord_y > 0) ? cord_x + (cord_y >>> cord_i) :
                                   (cord_y < 0) ? cord_x - (cord_y >>> cord_i) : cord_x;
    wire signed [31:0] it_y_next = (cord_y > 0) ? cord_y - (cord_x >>> cord_i) :
                                   (cord_y < 0) ? cord_y + (cord_x >>> cord_i) : cord_y;
    wire signed [31:0] it_z_next = (cord_y > 0) ? cord_z + atan_i :
                                   (cord_y < 0) ? cord_z - atan_i : cord_z;

    // Dobra |z| para 0..180, aplica flip e arredonda para inteiro
    wire signed [31:0] folded_z   = (it_z_next < 0) ? -it_z_next : it_z_next;
    wire signed [31:0] flipped_z  = lat_flip ? (32'sd46080 - folded_z) : folded_z;
    wire signed [31:0] rounded_deg = (flipped_z + 32'sd128) >>> 8;
    wire [7:0]         angle_next  = rounded_deg[7:0];

    // Preparacao CORDIC: amostra nova (fresca) e pendente (enquanto ocupado)
    wire signed [31:0] prep_f_x = prep_x(rot_a_next, rot_b_next);
    wire signed [31:0] prep_f_y = prep_y(rot_a_next, rot_b_next);
    wire signed [31:0] prep_f_z = prep_z(rot_a_next, rot_b_next);
    wire signed [31:0] prep_p_x = prep_x(pend_a, pend_b);
    wire signed [31:0] prep_p_y = prep_y(pend_a, pend_b);
    wire signed [31:0] prep_p_z = prep_z(pend_a, pend_b);

    // ---------------- Buffer circular do atraso ----------------
    reg [7:0] lag_buf [0:LAG_SAMPLES-1];
    reg [3:0] lag_ptr;

    integer k;

    always @(posedge clk) begin
        if (rst) begin
            sum_x       <= 21'sd0;
            sum_y       <= 21'sd0;
            sum_z       <= 21'sd0;
            wr_ptr      <= 4'd0;
            cord_x      <= 32'sd0;
            cord_y      <= 32'sd0;
            cord_z      <= 32'sd0;
            cord_i      <= 4'd0;
            cord_busy   <= 1'b0;
            lat_mag_ok  <= 1'b0;
            lat_flip    <= 1'b0;
            pend_flag   <= 1'b0;
            pend_mag_ok <= 1'b0;
            pend_flip   <= 1'b0;
            pend_a      <= 21'sd0;
            pend_b      <= 21'sd0;
            lag_ptr     <= 4'd0;
            angle_live  <= 8'd0;
            angle_lag   <= 8'd0;
            angle_valid <= 1'b0;
            angle_update <= 1'b0;
            for (k = 0; k < MA_N; k = k + 1) begin
                hist_x[k] <= 16'sd0;
                hist_y[k] <= 16'sd0;
                hist_z[k] <= 16'sd0;
            end
            for (k = 0; k < LAG_SAMPLES; k = k + 1) begin
                lag_buf[k] <= 8'd0;
            end
        end else begin
            angle_update <= 1'b0;

            // ---- Media movel: atualiza em toda amostra, mesmo ocupado ----
            if (sample_valid) begin
                hist_x[wr_ptr] <= ax;
                hist_y[wr_ptr] <= ay;
                hist_z[wr_ptr] <= az;
                sum_x          <= sum_x_next;
                sum_y          <= sum_y_next;
                sum_z          <= sum_z_next;
                wr_ptr         <= wr_ptr + 1'b1;
                if (!cord_busy) begin
                    cord_x     <= prep_f_x;
                    cord_y     <= prep_f_y;
                    cord_z     <= prep_f_z;
                    cord_i     <= 4'd0;
                    cord_busy  <= 1'b1;
                    lat_mag_ok <= mag_ok_next;
                    lat_flip   <= sw_flip;
                end else begin
                    pend_a      <= rot_a_next;
                    pend_b      <= rot_b_next;
                    pend_mag_ok <= mag_ok_next;
                    pend_flip   <= sw_flip;
                    pend_flag   <= 1'b1;
                end
            end

            // ---- CORDIC: 1 iteracao por ciclo, 12 no total ----
            if (cord_busy) begin
                if (cord_i == (CORDIC_ITERS - 1)) begin
                    // Fim: it_z_next ja inclui a 12a iteracao
                    if (pend_flag) begin
                        cord_x      <= prep_p_x;
                        cord_y      <= prep_p_y;
                        cord_z      <= prep_p_z;
                        cord_i      <= 4'd0;
                        lat_mag_ok  <= pend_mag_ok;
                        lat_flip    <= pend_flip;
                        pend_flag   <= 1'b0;
                        // cord_busy permanece 1
                    end else begin
                        cord_busy <= 1'b0;
                        cord_i    <= 4'd0;
                    end
                    if (lat_mag_ok) begin
                        angle_live   <= angle_next;
                        angle_valid  <= 1'b1;
                        angle_update <= 1'b1;
                        angle_lag    <= lag_buf[lag_ptr];
                        lag_buf[lag_ptr] <= angle_next;
                        if (lag_ptr == (LAG_SAMPLES - 1))
                            lag_ptr <= 4'd0;
                        else
                            lag_ptr <= lag_ptr + 1'b1;
                    end else begin
                        angle_valid <= 1'b0; // angle_live mantem o ultimo valido
                    end
                end else begin
                    cord_x <= it_x_next;
                    cord_y <= it_y_next;
                    cord_z <= it_z_next;
                    cord_i <= cord_i + 1'b1;
                end
            end
        end
    end

endmodule
