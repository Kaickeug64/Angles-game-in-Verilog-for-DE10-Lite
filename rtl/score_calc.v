// score_calc.v
// Calculo da pontuacao de uma rodada (0..1000) com pipeline registrado.
//   err = min(|player-T|, |player-(180-T)|)
//   P   = (1 - err/45)^2      (0 se err >= 45)
//   Tf  = 1 - max(0, t-1)/9   (t em segundos, 0..10)
//   Score = 1000 * P * (0.85 + 0.15*Tf)
//
// As tabelas P (err 0..45) e W (t_ds 0..100) sao localparam.
// t_ds e o tempo em decimos de segundo (0..100); t = t_ds/10.
// Fluxo: start -> stage1 (tabelas) -> stage2 (P*W) -> stage3 (escala)
//        -> done (pulso de 1 ciclo). Erro 0 e t_ds <= 10 resulta em 1000.
// Verilog-2001. Sem latches.

module score_calc #(
    parameter E_MAX             = 45,
    parameter ACCEPT_SUPPLEMENT = 1
)(
    input  wire        clk,
    input  wire        rst,
    input  wire        start,
    input  wire [7:0]  target,     // angulo alvo 0..180
    input  wire [7:0]  player,     // angulo do jogador 0..180
    input  wire [7:0]  time_ds,    // decimos de segundo, 0..100
    output reg  [15:0] score,      // 0..1000
    output reg         done
);

    localparam integer Q16_SHIFT = 32;
    localparam [63:0]  HALF      = 64'd2147483648; // 2^31 para arredondar
    localparam [31:0]  SCORE_MAX = 32'd1000;

    // ---------- Tabela P (Q16) por erro 0..45 ----------
    localparam [16:0] P_E0  = 17'd65536;
    localparam [16:0] P_E1  = 17'd62656;
    localparam [16:0] P_E2  = 17'd59840;
    localparam [16:0] P_E3  = 17'd57089;
    localparam [16:0] P_E4  = 17'd54403;
    localparam [16:0] P_E5  = 17'd51782;
    localparam [16:0] P_E6  = 17'd49225;
    localparam [16:0] P_E7  = 17'd46733;
    localparam [16:0] P_E8  = 17'd44306;
    localparam [16:0] P_E9  = 17'd41943;
    localparam [16:0] P_E10 = 17'd39645;
    localparam [16:0] P_E11 = 17'd37412;
    localparam [16:0] P_E12 = 17'd35244;
    localparam [16:0] P_E13 = 17'd33140;
    localparam [16:0] P_E14 = 17'd31101;
    localparam [16:0] P_E15 = 17'd29127;
    localparam [16:0] P_E16 = 17'd27218;
    localparam [16:0] P_E17 = 17'd25373;
    localparam [16:0] P_E18 = 17'd23593;
    localparam [16:0] P_E19 = 17'd21878;
    localparam [16:0] P_E20 = 17'd20227;
    localparam [16:0] P_E21 = 17'd18641;
    localparam [16:0] P_E22 = 17'd17120;
    localparam [16:0] P_E23 = 17'd15664;
    localparam [16:0] P_E24 = 17'd14272;
    localparam [16:0] P_E25 = 17'd12945;
    localparam [16:0] P_E26 = 17'd11683;
    localparam [16:0] P_E27 = 17'd10486;
    localparam [16:0] P_E28 = 17'd9353;
    localparam [16:0] P_E29 = 17'd8285;
    localparam [16:0] P_E30 = 17'd7282;
    localparam [16:0] P_E31 = 17'd6343;
    localparam [16:0] P_E32 = 17'd5469;
    localparam [16:0] P_E33 = 17'd4660;
    localparam [16:0] P_E34 = 17'd3916;
    localparam [16:0] P_E35 = 17'd3236;
    localparam [16:0] P_E36 = 17'd2621;
    localparam [16:0] P_E37 = 17'd2071;
    localparam [16:0] P_E38 = 17'd1586;
    localparam [16:0] P_E39 = 17'd1165;
    localparam [16:0] P_E40 = 17'd809;
    localparam [16:0] P_E41 = 17'd518;
    localparam [16:0] P_E42 = 17'd291;
    localparam [16:0] P_E43 = 17'd129;
    localparam [16:0] P_E44 = 17'd32;
    localparam [16:0] P_E45 = 17'd0;

    // Tabela W (Q16) por tempo em decimos de segundo 0..100.
    localparam [16:0] W_T0   = 17'd65536;
    localparam [16:0] W_T1   = 17'd65536;
    localparam [16:0] W_T2   = 17'd65536;
    localparam [16:0] W_T3   = 17'd65536;
    localparam [16:0] W_T4   = 17'd65536;
    localparam [16:0] W_T5   = 17'd65536;
    localparam [16:0] W_T6   = 17'd65536;
    localparam [16:0] W_T7   = 17'd65536;
    localparam [16:0] W_T8   = 17'd65536;
    localparam [16:0] W_T9   = 17'd65536;
    localparam [16:0] W_T10  = 17'd65536;
    localparam [16:0] W_T11  = 17'd65427;
    localparam [16:0] W_T12  = 17'd65318;
    localparam [16:0] W_T13  = 17'd65208;
    localparam [16:0] W_T14  = 17'd65099;
    localparam [16:0] W_T15  = 17'd64990;
    localparam [16:0] W_T16  = 17'd64881;
    localparam [16:0] W_T17  = 17'd64771;
    localparam [16:0] W_T18  = 17'd64662;
    localparam [16:0] W_T19  = 17'd64553;
    localparam [16:0] W_T20  = 17'd64444;
    localparam [16:0] W_T21  = 17'd64335;
    localparam [16:0] W_T22  = 17'd64225;
    localparam [16:0] W_T23  = 17'd64116;
    localparam [16:0] W_T24  = 17'd64007;
    localparam [16:0] W_T25  = 17'd63898;
    localparam [16:0] W_T26  = 17'd63788;
    localparam [16:0] W_T27  = 17'd63679;
    localparam [16:0] W_T28  = 17'd63570;
    localparam [16:0] W_T29  = 17'd63461;
    localparam [16:0] W_T30  = 17'd63351;
    localparam [16:0] W_T31  = 17'd63242;
    localparam [16:0] W_T32  = 17'd63133;
    localparam [16:0] W_T33  = 17'd63024;
    localparam [16:0] W_T34  = 17'd62915;
    localparam [16:0] W_T35  = 17'd62805;
    localparam [16:0] W_T36  = 17'd62696;
    localparam [16:0] W_T37  = 17'd62587;
    localparam [16:0] W_T38  = 17'd62478;
    localparam [16:0] W_T39  = 17'd62368;
    localparam [16:0] W_T40  = 17'd62259;
    localparam [16:0] W_T41  = 17'd62150;
    localparam [16:0] W_T42  = 17'd62041;
    localparam [16:0] W_T43  = 17'd61932;
    localparam [16:0] W_T44  = 17'd61822;
    localparam [16:0] W_T45  = 17'd61713;
    localparam [16:0] W_T46  = 17'd61604;
    localparam [16:0] W_T47  = 17'd61495;
    localparam [16:0] W_T48  = 17'd61385;
    localparam [16:0] W_T49  = 17'd61276;
    localparam [16:0] W_T50  = 17'd61167;
    localparam [16:0] W_T51  = 17'd61058;
    localparam [16:0] W_T52  = 17'd60948;
    localparam [16:0] W_T53  = 17'd60839;
    localparam [16:0] W_T54  = 17'd60730;
    localparam [16:0] W_T55  = 17'd60621;
    localparam [16:0] W_T56  = 17'd60512;
    localparam [16:0] W_T57  = 17'd60402;
    localparam [16:0] W_T58  = 17'd60293;
    localparam [16:0] W_T59  = 17'd60184;
    localparam [16:0] W_T60  = 17'd60075;
    localparam [16:0] W_T61  = 17'd59965;
    localparam [16:0] W_T62  = 17'd59856;
    localparam [16:0] W_T63  = 17'd59747;
    localparam [16:0] W_T64  = 17'd59638;
    localparam [16:0] W_T65  = 17'd59529;
    localparam [16:0] W_T66  = 17'd59419;
    localparam [16:0] W_T67  = 17'd59310;
    localparam [16:0] W_T68  = 17'd59201;
    localparam [16:0] W_T69  = 17'd59092;
    localparam [16:0] W_T70  = 17'd58982;
    localparam [16:0] W_T71  = 17'd58873;
    localparam [16:0] W_T72  = 17'd58764;
    localparam [16:0] W_T73  = 17'd58655;
    localparam [16:0] W_T74  = 17'd58545;
    localparam [16:0] W_T75  = 17'd58436;
    localparam [16:0] W_T76  = 17'd58327;
    localparam [16:0] W_T77  = 17'd58218;
    localparam [16:0] W_T78  = 17'd58109;
    localparam [16:0] W_T79  = 17'd57999;
    localparam [16:0] W_T80  = 17'd57890;
    localparam [16:0] W_T81  = 17'd57781;
    localparam [16:0] W_T82  = 17'd57672;
    localparam [16:0] W_T83  = 17'd57562;
    localparam [16:0] W_T84  = 17'd57453;
    localparam [16:0] W_T85  = 17'd57344;
    localparam [16:0] W_T86  = 17'd57235;
    localparam [16:0] W_T87  = 17'd57126;
    localparam [16:0] W_T88  = 17'd57016;
    localparam [16:0] W_T89  = 17'd56907;
    localparam [16:0] W_T90  = 17'd56798;
    localparam [16:0] W_T91  = 17'd56689;
    localparam [16:0] W_T92  = 17'd56579;
    localparam [16:0] W_T93  = 17'd56470;
    localparam [16:0] W_T94  = 17'd56361;
    localparam [16:0] W_T95  = 17'd56252;
    localparam [16:0] W_T96  = 17'd56143;
    localparam [16:0] W_T97  = 17'd56033;
    localparam [16:0] W_T98  = 17'd55924;
    localparam [16:0] W_T99  = 17'd55815;
    localparam [16:0] W_T100 = 17'd55706;

    // ---------- Tabelas como funcoes (sem latches) ----------
    function [16:0] p_table;
        input [8:0] err;
        begin
            case (err)
                9'd0:  p_table = P_E0;
                9'd1:  p_table = P_E1;
                9'd2:  p_table = P_E2;
                9'd3:  p_table = P_E3;
                9'd4:  p_table = P_E4;
                9'd5:  p_table = P_E5;
                9'd6:  p_table = P_E6;
                9'd7:  p_table = P_E7;
                9'd8:  p_table = P_E8;
                9'd9:  p_table = P_E9;
                9'd10: p_table = P_E10;
                9'd11: p_table = P_E11;
                9'd12: p_table = P_E12;
                9'd13: p_table = P_E13;
                9'd14: p_table = P_E14;
                9'd15: p_table = P_E15;
                9'd16: p_table = P_E16;
                9'd17: p_table = P_E17;
                9'd18: p_table = P_E18;
                9'd19: p_table = P_E19;
                9'd20: p_table = P_E20;
                9'd21: p_table = P_E21;
                9'd22: p_table = P_E22;
                9'd23: p_table = P_E23;
                9'd24: p_table = P_E24;
                9'd25: p_table = P_E25;
                9'd26: p_table = P_E26;
                9'd27: p_table = P_E27;
                9'd28: p_table = P_E28;
                9'd29: p_table = P_E29;
                9'd30: p_table = P_E30;
                9'd31: p_table = P_E31;
                9'd32: p_table = P_E32;
                9'd33: p_table = P_E33;
                9'd34: p_table = P_E34;
                9'd35: p_table = P_E35;
                9'd36: p_table = P_E36;
                9'd37: p_table = P_E37;
                9'd38: p_table = P_E38;
                9'd39: p_table = P_E39;
                9'd40: p_table = P_E40;
                9'd41: p_table = P_E41;
                9'd42: p_table = P_E42;
                9'd43: p_table = P_E43;
                9'd44: p_table = P_E44;
                9'd45: p_table = P_E45;
                default: p_table = 17'd0;
            endcase
        end
    endfunction

    function [16:0] w_table;
        input [7:0] td;
        begin
            case (td)
                8'd0:   w_table = W_T0;
                8'd1:   w_table = W_T1;
                8'd2:   w_table = W_T2;
                8'd3:   w_table = W_T3;
                8'd4:   w_table = W_T4;
                8'd5:   w_table = W_T5;
                8'd6:   w_table = W_T6;
                8'd7:   w_table = W_T7;
                8'd8:   w_table = W_T8;
                8'd9:   w_table = W_T9;
                8'd10:  w_table = W_T10;
                8'd11:  w_table = W_T11;
                8'd12:  w_table = W_T12;
                8'd13:  w_table = W_T13;
                8'd14:  w_table = W_T14;
                8'd15:  w_table = W_T15;
                8'd16:  w_table = W_T16;
                8'd17:  w_table = W_T17;
                8'd18:  w_table = W_T18;
                8'd19:  w_table = W_T19;
                8'd20:  w_table = W_T20;
                8'd21:  w_table = W_T21;
                8'd22:  w_table = W_T22;
                8'd23:  w_table = W_T23;
                8'd24:  w_table = W_T24;
                8'd25:  w_table = W_T25;
                8'd26:  w_table = W_T26;
                8'd27:  w_table = W_T27;
                8'd28:  w_table = W_T28;
                8'd29:  w_table = W_T29;
                8'd30:  w_table = W_T30;
                8'd31:  w_table = W_T31;
                8'd32:  w_table = W_T32;
                8'd33:  w_table = W_T33;
                8'd34:  w_table = W_T34;
                8'd35:  w_table = W_T35;
                8'd36:  w_table = W_T36;
                8'd37:  w_table = W_T37;
                8'd38:  w_table = W_T38;
                8'd39:  w_table = W_T39;
                8'd40:  w_table = W_T40;
                8'd41:  w_table = W_T41;
                8'd42:  w_table = W_T42;
                8'd43:  w_table = W_T43;
                8'd44:  w_table = W_T44;
                8'd45:  w_table = W_T45;
                8'd46:  w_table = W_T46;
                8'd47:  w_table = W_T47;
                8'd48:  w_table = W_T48;
                8'd49:  w_table = W_T49;
                8'd50:  w_table = W_T50;
                8'd51:  w_table = W_T51;
                8'd52:  w_table = W_T52;
                8'd53:  w_table = W_T53;
                8'd54:  w_table = W_T54;
                8'd55:  w_table = W_T55;
                8'd56:  w_table = W_T56;
                8'd57:  w_table = W_T57;
                8'd58:  w_table = W_T58;
                8'd59:  w_table = W_T59;
                8'd60:  w_table = W_T60;
                8'd61:  w_table = W_T61;
                8'd62:  w_table = W_T62;
                8'd63:  w_table = W_T63;
                8'd64:  w_table = W_T64;
                8'd65:  w_table = W_T65;
                8'd66:  w_table = W_T66;
                8'd67:  w_table = W_T67;
                8'd68:  w_table = W_T68;
                8'd69:  w_table = W_T69;
                8'd70:  w_table = W_T70;
                8'd71:  w_table = W_T71;
                8'd72:  w_table = W_T72;
                8'd73:  w_table = W_T73;
                8'd74:  w_table = W_T74;
                8'd75:  w_table = W_T75;
                8'd76:  w_table = W_T76;
                8'd77:  w_table = W_T77;
                8'd78:  w_table = W_T78;
                8'd79:  w_table = W_T79;
                8'd80:  w_table = W_T80;
                8'd81:  w_table = W_T81;
                8'd82:  w_table = W_T82;
                8'd83:  w_table = W_T83;
                8'd84:  w_table = W_T84;
                8'd85:  w_table = W_T85;
                8'd86:  w_table = W_T86;
                8'd87:  w_table = W_T87;
                8'd88:  w_table = W_T88;
                8'd89:  w_table = W_T89;
                8'd90:  w_table = W_T90;
                8'd91:  w_table = W_T91;
                8'd92:  w_table = W_T92;
                8'd93:  w_table = W_T93;
                8'd94:  w_table = W_T94;
                8'd95:  w_table = W_T95;
                8'd96:  w_table = W_T96;
                8'd97:  w_table = W_T97;
                8'd98:  w_table = W_T98;
                8'd99:  w_table = W_T99;
                8'd100: w_table = W_T100;
                default: w_table = W_T100;
            endcase
        end
    endfunction

    // ---------- Estagio combinacional de erro ----------
    wire [8:0] t9 = {1'b0, target};
    wire [8:0] p9 = {1'b0, player};
    wire [8:0] s9 = 9'd180 - t9;          // 180 - target
    wire [8:0] d1 = (t9 > p9) ? (t9 - p9) : (p9 - t9);
    wire [8:0] d2 = (s9 > p9) ? (s9 - p9) : (p9 - s9);
    wire [8:0] err = (ACCEPT_SUPPLEMENT != 0 && d2 < d1) ? d2 : d1;

    // ---------- Estagios registrados ----------
    reg [16:0] p_s1, w_s1;
    reg        v_s1;
    reg [33:0] prod_s2;
    reg        v_s2;
    reg        v_s3;

    // Escala final (combinacional a partir do produto registrado)
    wire [63:0] scaled_score = ((prod_s2 * SCORE_MAX) + HALF) >> Q16_SHIFT;

    always @(posedge clk) begin
        if (rst) begin
            p_s1    <= 17'd0;
            w_s1    <= 17'd0;
            v_s1    <= 1'b0;
            prod_s2 <= 34'd0;
            v_s2    <= 1'b0;
            v_s3    <= 1'b0;
            score   <= 16'd0;
            done    <= 1'b0;
        end else begin
            // Estagio 1: consulta das tabelas
            p_s1 <= p_table(err);
            w_s1 <= w_table(time_ds);
            v_s1 <= start;

            // Estagio 2: multiplicacao P*W
            prod_s2 <= p_s1 * w_s1;
            v_s2    <= v_s1;

            // Estagio 3: escala final com arredondamento
            v_s3 <= v_s2;
            if (v_s2)
                score <= scaled_score[15:0];

            // done acompanha o pulso de validade do estagio 3
            done <= v_s3;
        end
    end

endmodule
