// score_calc.v
// Calculo da pontuacao de uma rodada (0..1000), aritmetica em ponto fixo Q16.
//   err  = min(|theta-T|, |theta-(180-T)|)   se ACCEPT_SUPPLEMENT=1
//   P    = ((E_MAX-err)/E_MAX)^2             (0 se err>=E_MAX)
//   Tf   = 1 - max(0, t-1)/9   (t em segundos, 0..10)
//   Score= 1000 * P * (0.85 + 0.15*Tf)
// Tudo combinacional; divisoes apenas por constantes (sintetizaveis).
// Verilog-2001.

module score_calc #(
    parameter E_MAX              = 45,
    parameter ACCEPT_SUPPLEMENT  = 1
)(
    input  wire [7:0]  target,     // angulo alvo 0..180
    input  wire [7:0]  player,     // angulo do jogador 0..180
    input  wire [3:0]  time_used,  // segundos usados (0..10)
    output reg  [15:0] score       // 0..1000
);

    integer diff1, diff2, err;
    integer pe, p_fp, tf_fp, w_fp;
    reg [63:0] score64;

    always @(*) begin
        diff1 = target - player;
        if (diff1 < 0) diff1 = -diff1;

        if (ACCEPT_SUPPLEMENT != 0) begin
            diff2 = (180 - target) - player;
            if (diff2 < 0) diff2 = -diff2;
            err = (diff1 < diff2) ? diff1 : diff2;
        end else begin
            err = diff1;
        end

        if (err >= E_MAX) begin
            score = 16'd0;
        end else begin
            pe   = E_MAX - err;                          // 1..45
            p_fp = (pe * pe * 65536) / (E_MAX * E_MAX);  // Q16

            if (time_used <= 1)
                tf_fp = 65536;
            else if (time_used >= 10)
                tf_fp = 0;
            else
                tf_fp = (10 - time_used) * 65536 / 9;    // Q16

            w_fp = (85 * 65536 + 15 * tf_fp) / 100;      // Q16

            score64 = (64'd1000 * p_fp * w_fp) >> 32;    // >>32 = /65536^2
            score   = score64[15:0];
        end
    end

endmodule
