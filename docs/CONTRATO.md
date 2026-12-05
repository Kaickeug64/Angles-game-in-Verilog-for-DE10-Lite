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
- SW[8:7]: par de eixos do sensor: 00=XY, 01=XZ, 10=YZ (11 = XY reservado).
- SW[5]: sw_rot90 — usa (b,-a) no lugar de (a,b) (desloca a referência 90°).
- SW[6]: sw_flip — inverte o eixo a (ângulo vira 180-theta).
- SW[9]: modo calibração (displays mostram o ângulo ao vivo e o par de eixos
  selecionado em qualquer estado, sem alterar o estado do jogo; docs/DISPLAY.md).

## 3. Regras do jogo
- Estados: IDLE, WAIT_GEN, SHOW_TARGET (3 s), PLAYING (10 s), ROUND_RESULT (3 s), FINAL.
  SHOW_TARGET/ROUND_RESULT duram exatos 3,0 s desde a entrada: contador de
  décimos zerado na entrada (30º tick de 100 ms sai) e `tick_resync` zera a
  fase do divisor de 100 ms na entrada de SHOW_TARGET/PLAYING/ROUND_RESULT
  (em PLAYING, `t_ds` começa em 0 de forma exata).
- 3 rodadas. Alvo T inteiro de 0 a 180, sorteado por rejeição (amostra lfsr[7:0], descarta se > 180).
- Aceita T ou 180-T: err = min(|a-T|, |a-(180-T)|).
- Tempo medido em décimos de segundo (t_ds, 0..100), contado desde o início de PLAYING.
  Timeout em 10 s pontua com `player_lag` (como na confirmação) e
  `t_ds=100`, ou seja, fator de tempo zero.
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
  Com USE_SENSOR=1 (default; revisões principal e game_sensor_4wire):
  live/lag/valid vêm de angle_calc (angle_calc mantém o último valor válido
  quando angle_valid=0) e os pinos GSENSOR_* reais são dirigidos por
  adxl345_ctrl (SDI bidirecional em 3 fios; MOSI/MISO em 4 fios).
  Com USE_SENSOR=0 (revisão game_manual): live = lag = ângulo manual
  (inicia em 90), valid = 1 — comportamento idêntico ao P1 — e os pinos
  GSENSOR_* ficam inativos (CS_N=1, SCLK=1, SDI/SDO em alta impedância).
  O display mostra player_live (tracos se player_valid=0). Ao confirmar, a
  pontuação usa player_lag (o clique no botão mexe a placa).
  Parâmetros do top: USE_SENSOR (default 1), SPI_3WIRE (default 1; a revisão
  game_sensor_4wire usa 0 via macro SPI_4WIRE, como as revisões de teste),
  CLK_FREQ_HZ (default 50_000_000; reduzido apenas em simulação) e os
  temporizadores do sensor SENSOR_POR_CYCLES/POLL_CYCLES/RETRY_CYCLES/
  TIMEOUT_CYCLES/SPI_HALF_CYCLES (defaults = hardware; reduzidos só em
  simulação). Revisões Quartus: principal (3 fios, USE_SENSOR=1),
  game_sensor_4wire (USE_SENSOR=1, SPI_3WIRE=0), game_manual (USE_SENSOR=0),
  smoke_test, sensor_test_3wire, sensor_test_4wire.

Módulo score_calc (interface final):
  entradas: clk, rst, start, target[7:0], player[7:0], time_ds[7:0] (0..100)
  saídas: score[15:0] (0..1000), done (pulso de 1 ciclo)
  Pipeline registrado de 3 estágios: start -> tabelas P/W (localparam) ->
  multiplicação P*W -> escala final. Erro 0 com t_ds <= 10 dá exatamente 1000;
  nos demais casos a tolerância é 1 ponto em relação ao modelo arredondado.

Módulo game_fsm (interface final):
  entradas: clk, rst, key_gen (KEY[1] ao pressionar), key_confirm (KEY[0] ao
  pressionar), sw_restart (qualquer transição de SW[0]), tick_100ms, tick_1s
  (legado, não usado pela FSM), player_lag[7:0], rng_angle[7:0]
  (o timeout também usa `player_lag`, com `time_ds=100`)
  saídas: state[2:0] (IDLE=0, WAIT_GEN=1, SHOW_TARGET=2, PLAYING=3,
  ROUND_RESULT=4, FINAL=5), round[1:0], target[7:0], time_ds[7:0],
  round_score[15:0], total[15:0], timeout, tick_resync (zera a fase do
  clk_tick_gen na entrada de SHOW_TARGET/PLAYING/ROUND_RESULT)
  A FSM instancia score_calc; usa player_lag no clique e time_ds=100 no timeout.
  Média final = (S1+S2+S3)/3, calculada por recíproco exato (21846/2^16) para
  evitar divisor combinacional.

## 5. Display (layout final documentado em docs/DISPLAY.md)
IDLE: "PLAY" em HEX3..0 | WAIT_GEN: "r"+rodada em HEX5-4, "----" em HEX3..0
SHOW_TARGET: alvo em HEX2..0 | PLAYING: alvo em HEX5..3, ângulo vivo em HEX2..0
ROUND_RESULT: alterna a cada 1 s entre ângulos e pontuação da rodada
FINAL: "Sc" em HEX5-4, total (4 dígitos) em HEX3..0
LEDR: durante PLAYING, barra de tempo (um LED apaga por segundo). FINAL: barra = total/100.

## Log de mudanças
- P6: tempos exatos — SHOW_TARGET/ROUND_RESULT contam 30 ticks de 100 ms
  desde a entrada (contador zerado na entrada, sem depender da fase do
  tick_1s) e `clk_tick_gen` ganhou a entrada `resync`, acionada pela FSM
  (`tick_resync`) na entrada de SHOW_TARGET/PLAYING/ROUND_RESULT, para
  `t_ds` começar em 0 exato. `tick_1s` segue na interface da FSM por
  compatibilidade, mas não é mais usado por ela.
- P6 (fechamento P5): display de calibração mostra "XY" para
  `axis_sel=11` (reservado = XY no cálculo; antes mostrava XZ, P5-M1);
  timeout documentado como `player_lag` com `t_ds=100` (P5-M4, já era o
  comportamento do RTL); partida humana em simulação
  (`make -C sim demo_humano`) com bounce real do debounce de 20 ms.
  Conferência contra o PDF do datasheet ADXL345 pendente: o arquivo não
  está no repo (ver `docs/REVISAO_DATASHEET.md`).
- Sem placa até segunda: toda a lógica deve ser provada em simulação. A pinagem tem
  verificação independente (docs/PINOS_VERIFICACAO.md).
- Ajustes por chave, para não recompilar no laboratório: SW[5] gira 90 graus o par de eixos
  (usa (b,-a) no lugar de (a,b)); SW[6] inverte o eixo a (ângulo vira 180-theta).
  Junto com SW[8:7] cobrem qualquer orientação de montagem do sensor.
- USE_SENSOR é `parameter` do top (exceção à regra de localparam). A revisão
  game_manual o sobrescreve com 0 via macro NO_SENSOR (VERILOG_MACRO): em
  teste real, `set_parameter` foi ignorado pelo Quartus 25.1 para este
  parâmetro (revisão seguia com USE_SENSOR=1), então vale o mecanismo de
  macro já comprovado nas revisões de 4 fios.
- P1 (agente GAME): score_calc refeito com tabelas P/W em localparam e pipeline de
  3 estágios (start/done), lfsr_rng com rejeição (sem warning 10230), clk_tick_gen
  com tick_100ms, sync_debounce_edge com any_edge e ângulo manual SW[3:2] com
  autorepeat de 40 ms. FSM extraída para game_fsm (6 estados, 3 rodadas, média).
  Revisão Quartus game_manual criada (project/game_manual.qsf, USE_SENSOR=0).
  Layout final em docs/DISPLAY.md. Simulação: make -C sim (7 TBs) e make -C sim demo.
- P3+P4 (integração): merge de feature/sensor (adxl345_ctrl/spi_master,
  angle_calc, sensor_test_top, modelo ADXL345) mantendo as 5 revisões
  anteriores; angles_game_top integra o sensor (USE_SENSOR default 1,
  SPI_3WIRE default 1, SW[9:5] do sensor, modo calibração SW[9], tracos com
  player_valid=0) e a revisão game_sensor_4wire é criada (macro SPI_4WIRE).
  seg7_decoder ganha os códigos 20='X' e 21='Z' (display de calibração).
  Validação de sistema em tb/tb_sistema_sensor.v (3 e 4 fios) e
  `make -C sim demo_sensor`. Simulação total: make -C sim.
