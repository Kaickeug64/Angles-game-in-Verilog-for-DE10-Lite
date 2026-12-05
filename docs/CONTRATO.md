# CONTRATO DO PROJETO: ANGLE GAME (DE10-Lite)

Fonte única de verdade para interfaces. Se mudar uma interface, edite este arquivo
e registre a mudança no Log no final.

## 1. Regras gerais
- Verilog-2001 no RTL (sem SystemVerilog). Testbenches podem usar iverilog -g2012.
- Clock único MAX10_CLK1_50 (50 MHz). Reset síncrono interno (power-on por contador).
  Botões nunca são reset.
- Sem latches, sem `initial` no RTL, parâmetros em `localparam` no topo, comentários em português.
- Toda entrada externa passa por sincronizador 2FF. Botões e chaves também por debounce de
  20 ms (sync_debounce_edge). KEY e HEX são ativos em nível baixo; LEDR é ativo em alto.
- Top-level: `angles_game_top` (NÃO renomear). Portas com os nomes da Terasic: MAX10_CLK1_50,
  KEY[1:0], SW[9:0], HEX0..HEX5 [7:0], LEDR[9:0], GSENSOR_CS_N, GSENSOR_SCLK, GSENSOR_SDI,
  GSENSOR_SDO, GSENSOR_INT[2:1] (direções conforme o Golden Top da Terasic).
- Testbenches: tb/tb_<modulo>.v, autoverificáveis, imprimem PASS ou FAIL. `make -C sim` roda
  todos (Icarus) e retorna erro se algum falhar.
- Build: project/build.sh <revisão>. Exige slack de setup >= 0 a 50 MHz.
- Pinos: project/de10lite_pins.tcl é a única fonte de pinagem. Nunca invente pino.

## 2. Controles
- KEY[1]: GERAR alvo (dispara ao PRESSIONAR; KEY é ativo-baixo, inverter antes do debounce).
- KEY[0]: CONFIRMAR (dispara ao PRESSIONAR).
- SW[0]: qualquer transição = INICIAR/REINICIAR, vale em qualquer estado (zera tudo).
- SW[3:2]: ângulo manual (só com USE_SENSOR=0). SW[2]=1 sobe, SW[3]=1 desce, 1 grau a cada 40 ms.
- SW[8:7]: par de eixos do sensor: 00=XY, 01=XZ, 10=YZ.
- SW[9]: modo calibração (displays mostram o ângulo ao vivo do sensor).

## 3. Regras do jogo
- Estados: IDLE, WAIT_GEN, SHOW_TARGET (3 s), PLAYING (10 s), ROUND_RESULT (~3 s), FINAL.
- 3 rodadas. Alvo T inteiro de 0 a 180, sorteado por rejeição (amostra lfsr[7:0], descarta se > 180).
- Aceita T ou 180-T: err = min(|a-T|, |a-(180-T)|).
- Tempo medido em décimos de segundo (t_ds, 0..100), contado desde o início de PLAYING.
  Timeout em 10 s trava o ângulo do instante final com fator de tempo zero.
- Pontuação da rodada (0..1000):
    P = (1 - err/45)^2, zero se err >= 45
    Tf = 1 - max(0, t - 1 s) / 9 s, limitado a [0,1]
    Score = 1000 * P * (0,85 + 0,15 * Tf)
  Erro 0 com t <= 1 s dá EXATAMENTE 1000. Implementar com tabelas (P por err 0..45; peso por
  t_ds) e multiplicação registrada em pipeline. Sem divisão combinacional.
- Total = (S1+S2+S3)/3, inteiro 0..1000, exibido com 4 dígitos.

## 4. Interfaces
Sensor (módulo adxl345_ctrl):
  saídas: ax[15:0], ay[15:0], az[15:0] (signed), sample_valid (pulso de 1 ciclo por leitura,
  ~100 Hz), init_done, devid_ok (DEVID lido == 0xE5), sensor_error.
Ângulo (módulo angle_calc):
  entradas: clk, rst, ax, ay, az, sample_valid, axis_sel[1:0]
  saídas: angle_live[7:0] (0..180), angle_lag[7:0] (valor de LAG_MS atrás, padrão 150 ms),
  angle_valid (1 = magnitude no plano acima do limiar), angle_update (pulso).
  Convenção física de eixos e de 0 grau: docs/EIXOS.md (definida pelo agente SENSOR).
Lado do jogo (top):
  player_live[7:0], player_lag[7:0], player_valid.
  Com USE_SENSOR=0: live = lag = ângulo manual (inicia em 90), valid = 1.
  O display mostra player_live. Ao confirmar, a pontuação usa player_lag (o clique no botão
  mexe a placa).
Módulo game_fsm e score_calc: o agente GAME documenta aqui a interface final.

## 5. Display (base; o agente GAME fecha e documenta o layout final)
IDLE: "PLAY" em HEX3..0 | WAIT_GEN: "r"+rodada em HEX5-4, "----" em HEX3..0
SHOW_TARGET: alvo em HEX2..0 | PLAYING: alvo em HEX5..3, ângulo vivo em HEX2..0
ROUND_RESULT: alterna a cada 1 s entre ângulos e pontuação da rodada
FINAL: "Sc" em HEX5-4, total (4 dígitos) em HEX3..0
LEDR: durante PLAYING, barra de tempo (um LED apaga por segundo). FINAL: barra = total/100.

## Log de mudanças
- Sem placa até segunda: toda a lógica deve ser provada em simulação. A pinagem tem
  verificação independente (docs/PINOS_VERIFICACAO.md).
- Ajustes por chave, para não recompilar no laboratório: SW[5] gira 90 graus o par de eixos
  (usa (b,-a) no lugar de (a,b)); SW[6] inverte o eixo a (ângulo vira 180-theta).
  Junto com SW[8:7] cobrem qualquer orientação de montagem do sensor.
- USE_SENSOR é `parameter` do top (exceção à regra de localparam), para a revisão
  game_manual sobrescrevê-lo com 0.
