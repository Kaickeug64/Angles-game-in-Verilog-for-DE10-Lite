// angle_calc.v
// Media movel de 16 amostras por eixo + selecao do par de eixos + CORDIC
// vectoring iterativo (12 iteracoes, 2 ciclos por iteracao) para atan2,
// dobrado para 0..180 graus inteiros. Buffer circular de saida atrasada.
// Entradas de controle: axis_sel (00=XY, 01=XZ, 10=YZ, 11=XY reservado),
// sw_rot90 (usa (b,-a) no lugar de (a,b)) e sw_flip (angulo vira 180-theta),
// cf. docs/CONTRATO.md (SW[8:7], SW[5], SW[6]) e docs/EIXOS.md.
// angle_valid=1 sse a magnitude media no plano >= MAG_MIN (em contagens do
// sensor; ~0,5 g a 256 contagens/g), senao angle_live mantem o ultimo
// valor valido e angle_update nao pulsa. angle_update pulsa 1 ciclo quando
// angle_live recebe um valor valido novo. angle_lag e' o valor de
// LAG_SAMPLES atualizacoes atras (LAG_MS=150 ms a 100 Hz de amostras = 15).
// Pipeline em estagios (captura registrada -> magnitude/preparacao ->
// CORDIC -> finish) para fechar timing a 50 MHz; latencia total de ~28
// ciclos por amostra, irrelevante frente ao periodo de 10 ms do sensor.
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

    // Rotacao opcional de 90 graus do par: (a,b) -> (b,-a), ja na captura
    wire signed [20:0] rot_a_next = sw_rot90 ? avg_b_next : avg_a_next;
    wire signed [20:0] rot_b_next = sw_rot90 ? -avg_a_next : avg_b_next;

    // ---------------- Estagio de captura (registrado) ----------------
    reg signed [20:0] cap_a, cap_b;
    reg               cap_flip, cap_full;
    reg signed [20:0] pend_a, pend_b;
    reg               pend_flip, pend_mag_ok, pend_flag;
    // pend_mag_ok calculado na transferencia a partir de cap (registradores);
    // o caminho do disparo a partir de pend usa esse valor ja registrado.

    // Magnitude calculada a partir de registradores (caminho curto):
    // par capturado (cap) — usada no disparo do CORDIC
    reg cap_mag_ok;
    always @(*) begin
        cap_mag_ok = ((cap_a * cap_a + cap_b * cap_b) >= (MAG_MIN * MAG_MIN));
    end

    // ---------------- CORDIC vectoring (2 ciclos/iteracao) ----------------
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

    localparam PH_SHIFT = 2'd0;
    localparam PH_ADD   = 2'd1;
    localparam PH_FINA  = 2'd2;
    localparam PH_FINB  = 2'd3;

    reg signed [31:0] cord_x, cord_y, cord_z;
    reg signed [31:0] sh_x, sh_y, sh_atan;
    reg [3:0]         cord_i;
    reg [1:0]         cord_phase;
    reg               cord_busy;
    reg               lat_mag_ok, lat_flip;
    reg [7:0]         fin_deg;

    // Passo de soma do CORDIC a partir dos deslocamentos registrados
    wire signed [31:0] add_x_next = (cord_y > 0) ? cord_x + sh_y :
                                    (cord_y < 0) ? cord_x - sh_y : cord_x;
    wire signed [31:0] add_y_next = (cord_y > 0) ? cord_y - sh_x :
                                    (cord_y < 0) ? cord_y + sh_x : cord_y;
    wire signed [31:0] add_z_next = (cord_y > 0) ? cord_z + sh_atan :
                                    (cord_y < 0) ? cord_z - sh_atan : cord_z;

    // Finish A: dobra |z| para 0..180, aplica flip e arredonda (de cord_z final)
    wire signed [31:0] folded_z    = (cord_z < 0) ? -cord_z : cord_z;
    wire signed [31:0] flipped_z   = lat_flip ? (32'sd46080 - folded_z) : folded_z;
    wire signed [31:0] rounded_deg = (flipped_z + 32'sd128) >>> 8;

    // Preparacao CORDIC a partir da captura e do pendente
    wire signed [31:0] prep_c_x = prep_x(cap_a, cap_b);
    wire signed [31:0] prep_c_y = prep_y(cap_a, cap_b);
    wire signed [31:0] prep_c_z = prep_z(cap_a, cap_b);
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
            cap_a       <= 21'sd0;
            cap_b       <= 21'sd0;
            cap_flip    <= 1'b0;
            cap_full    <= 1'b0;
            pend_a      <= 21'sd0;
            pend_b      <= 21'sd0;
            pend_flip   <= 1'b0;
            pend_mag_ok <= 1'b0;
            pend_flag   <= 1'b0;
            cord_x      <= 32'sd0;
            cord_y      <= 32'sd0;
            cord_z      <= 32'sd0;
            sh_x        <= 32'sd0;
            sh_y        <= 32'sd0;
            sh_atan     <= 32'sd0;
            cord_i      <= 4'd0;
            cord_phase  <= PH_SHIFT;
            cord_busy   <= 1'b0;
            lat_mag_ok  <= 1'b0;
            lat_flip    <= 1'b0;
            fin_deg     <= 8'd0;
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

            // ---- Disparo/consumo da captura e do pendente (valores antigos) ----
            if (cord_busy && (cord_phase == PH_FINB)) begin
                // Finish B: publica fin_deg e dispara proximo, se houver
                if (lat_mag_ok) begin
                    angle_live   <= fin_deg;
                    angle_valid  <= 1'b1;
                    angle_update <= 1'b1;
                    angle_lag    <= lag_buf[lag_ptr];
                    lag_buf[lag_ptr] <= fin_deg;
                    if (lag_ptr == (LAG_SAMPLES - 1))
                        lag_ptr <= 4'd0;
                    else
                        lag_ptr <= lag_ptr + 1'b1;
                end else begin
                    angle_valid <= 1'b0; // angle_live mantem o ultimo valido
                end
                if (pend_flag) begin
                    cord_x      <= prep_p_x;
                    cord_y      <= prep_p_y;
                    cord_z      <= prep_p_z;
                    cord_i      <= 4'd0;
                    cord_phase  <= PH_SHIFT;
                    lat_mag_ok  <= pend_mag_ok;
                    lat_flip    <= pend_flip;
                    pend_flag   <= 1'b0;
                            // cord_busy permanece 1
                end else if (cap_full) begin
                    cord_x      <= prep_c_x;
                    cord_y      <= prep_c_y;
                    cord_z      <= prep_c_z;
                    cord_i      <= 4'd0;
                    cord_phase  <= PH_SHIFT;
                    lat_mag_ok  <= cap_mag_ok;
                    lat_flip    <= cap_flip;
                    cap_full    <= 1'b0;
                    // cord_busy permanece 1
                end else begin
                    cord_busy <= 1'b0;
                end
            end else if (!cord_busy && cap_full) begin
                cord_x      <= prep_c_x;
                cord_y      <= prep_c_y;
                cord_z      <= prep_c_z;
                cord_i      <= 4'd0;
                cord_phase  <= PH_SHIFT;
                cord_busy   <= 1'b1;
                lat_mag_ok  <= cap_mag_ok;
                lat_flip    <= cap_flip;
                cap_full    <= 1'b0;
            end else if (cord_busy && cap_full && !pend_flag) begin
                // Transfere a captura (antiga) para o pendente; a magnitude
                // ja' e' calculada aqui a partir dos registradores cap_*
                pend_a        <= cap_a;
                pend_b        <= cap_b;
                pend_flip     <= cap_flip;
                pend_mag_ok   <= cap_mag_ok;
                pend_flag     <= 1'b1;
                cap_full      <= 1'b0;
            end

            // ---- CORDIC: fases SHIFT/ADD/FINA (nao no ciclo de disparo) ----
            if (cord_busy && (cord_phase == PH_SHIFT)) begin
                sh_x       <= cord_x >>> cord_i;
                sh_y       <= cord_y >>> cord_i;
                sh_atan    <= atan_deg256(cord_i);
                cord_phase <= PH_ADD;
            end else if (cord_busy && (cord_phase == PH_ADD)) begin
                cord_x     <= add_x_next;
                cord_y     <= add_y_next;
                cord_z     <= add_z_next;
                cord_phase <= PH_SHIFT;
                if (cord_i == (CORDIC_ITERS - 1)) begin
                    cord_phase <= PH_FINA;
                end else begin
                    cord_i <= cord_i + 1'b1;
                end
            end else if (cord_busy && (cord_phase == PH_FINA)) begin
                fin_deg    <= rounded_deg[7:0];
                cord_phase <= PH_FINB;
            end

            // ---- Media movel + captura: por ultimo (consome valores antigos
            //      nas decisoes acima); em 100 Hz nunca colide na pratica ----
            if (sample_valid) begin
                hist_x[wr_ptr] <= ax;
                hist_y[wr_ptr] <= ay;
                hist_z[wr_ptr] <= az;
                sum_x          <= sum_x_next;
                sum_y          <= sum_y_next;
                sum_z          <= sum_z_next;
                wr_ptr         <= wr_ptr + 1'b1;
                cap_a          <= rot_a_next;
                cap_b          <= rot_b_next;
                cap_flip       <= sw_flip;
                cap_full       <= 1'b1;
            end
        end
    end

endmodule
