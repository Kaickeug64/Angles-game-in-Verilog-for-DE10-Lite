# ANGLE GAME — DE10-Lite (MAX 10)

Jogo de adivinhação de ângulo: a placa sorteia um alvo de 0–180°, o jogador
inclina a placa DE10-Lite (acelerômetro ADXL345) até o ângulo alvo e confirma
antes que o tempo acabe. São 3 rodadas; o total é a média das pontuações.

Detalhes formais em `docs/CONTRATO.md` (interfaces), `docs/DISPLAY.md`
(layout dos displays/LEDs) e `docs/EIXOS.md` (convenção física de eixos).
O kit de bancada (`.sof`s prontos + roteiro + diagnóstico) está em
`entrega_lab/` — comece por `entrega_lab/LEIA-ME_LAB.md`.

## Como jogar

1. **SW[0]** (qualquer transição) reinicia: visor mostra `PLAY`.
2. **KEY[1]** gera o alvo da rodada; ele fica 3 s no visor.
3. Incline a placa (ou use SW[2]/SW[3] na revisão manual) até o ângulo vivo
   (HEX2..0) igualar o alvo (HEX5..3). A barra de LEDR é o tempo restante.
4. **KEY[0]** confirma — vale o ângulo de ~150 ms antes do clique (compensar
   o tranco do botão). Placa deitada no plano errado mostra `---` e vale o
   último ângulo válido. Sem confirmar em 10 s: timeout com o ângulo de
   ~150 ms antes (`player_lag`) e fator de tempo zero.
5. 3 rodadas → `Sc` + total (0–1000). **KEY[1]** no FINAL começa outra partida.

Pontuação da rodada (0–1000): `P=(1−err/45)²` (zero se err ≥ 45°),
peso de tempo `0,85+0,15·Tf` com `Tf` caindo de 1 a 0 entre 1 s e 10 s;
`Score=1000·P·peso`. Erro 0 confirmado em ≤1 s vale exatamente 1000.
O algoritmo aceita o alvo `T` **ou** o suplementar `180−T`.

## Controles

| Controle | Função |
|---|---|
| KEY[1] | gerar alvo / nova partida no FINAL (ao pressionar) |
| KEY[0] | confirmar o ângulo (ao pressionar) |
| SW[0] | iniciar/reiniciar em qualquer estado (qualquer transição) |
| SW[9] | modo calibração: visor `c`+par+ângulo ao vivo, sem mexer no jogo |
| SW[8:7] | par de eixos do sensor: 00=XY, 01=XZ, 10=YZ |
| SW[6] | sw_flip: ângulo vira 180−θ (espelho) |
| SW[5] | sw_rot90: usa (b,−a) — desloca a referência 90° |
| SW[3]/SW[2] | só na revisão manual: desce/sobe o ângulo 1° a cada 40 ms |

Todos os botões/chaves passam por sincronizador + debounce de 20 ms.
KEY é ativo-baixo; HEX ativo-baixo; LEDR ativo-alto.

## Convenção de eixos

`θ = |atan2(b,a)|` do par selecionado (após média móvel de 16 amostras),
0–180°. Com o par XY: 0° = X para baixo, 90° = Y para baixo, 180° = X para
cima (sinais +1 g conforme `docs/EIXOS.md`). `angle_valid=0` quando a
magnitude no plano < MAG_MIN (~0,5 g) — placa deitada com par XY, por
exemplo. SW[5]/SW[6]/SW[8:7] cobrem qualquer orientação de montagem sem
recompilar: 12 combinações, calibre até a posição de 0° ler ~0 (SW[9]).

## Displays (resumo; completo em docs/DISPLAY.md)

| Estado | HEX5..HEX0 |
|---|---|
| IDLE | `PLAY` em HEX3..0 |
| WAIT_GEN | `r`+rodada, `----` |
| SHOW_TARGET | alvo (3 s) |
| PLAYING | alvo \| ângulo vivo (`---` se inválido); LEDR = tempo restante |
| ROUND_RESULT | alterna ângulos (1 s) / pontuação da rodada |
| FINAL | `Sc` + total (4 dígitos); LEDR = total/100 LEDs |
| Calibração (SW[9]) | `c` + par (XY/XZ/YZ) + ângulo ao vivo, em qualquer estado |

## Parâmetros

Top (`rtl/angles_game_top.v`): `USE_SENSOR` (1 = sensor; 0 = manual,
revisão `game_manual` via macro `NO_SENSOR`), `SPI_3WIRE` (1 = SDIO 3 fios;
0 = MOSI/MISO 4 fios, revisão `game_sensor_4wire` via macro `SPI_4WIRE`),
`CLK_FREQ_HZ` e os tempos do sensor (`SENSOR_POR/POLL/RETRY/TIMEOUT_CYCLES`,
`SENSOR_WARMUP_CYCLES`, `SPI_HALF_CYCLES`) reduzidos apenas em simulação.

- `E_MAX=45` (erro que zera a pontuação), `LAG_MS=150` (defasagem do
  `player_lag`, 15 amostras a ~100 Hz), `MAG_MIN=128` contagens (~0,5 g),
  tempos do jogo: SHOW_TARGET 3 s, PLAYING 10 s (timeout), ROUND_RESULT 3 s,
  ticks de 100 ms/1 s, debounce 20 ms, autorepeat manual 40 ms/°.

## Revisões Quartus (device 10M50DAF484C7G)

| Revisão | O que é |
|---|---|
| `Angles-game-in-Verilog-for-DE10-Lite` (principal) | jogo + sensor 3 fios |
| `game_sensor_4wire` | jogo + sensor 4 fios |
| `game_manual` | jogo com ângulo manual (USE_SENSOR=0) |
| `smoke_test` | LEDR=SW, segmentos em rotação, DP por KEY |
| `sensor_test_3wire` / `sensor_test_4wire` | teste do ADXL345 (DEVID, eixos, ângulo) |

Recursos da principal (Quartus 25.1std.0): 4.412 LEs (9%), 1.843 registradores,
77 pinos, 12 multiplicadores 9 bits; slack de setup +4,943 ns (pior corner),
0 erros/latches/critical warnings e Unconstrained Paths = 0 nas 6 revisões
(`quartus_sta`; os `set_false_path` de KEY/SW/HEX/LEDR usam o curinga `[*]`).
SHOW_TARGET e ROUND_RESULT duram exatos 3,0 s desde a entrada no estado.

## Compilar, simular e gravar

```bash
make -C sim                 # 12 testbenches (inclui sistema com sensor 3/4 fios)
make -C sim demo_humano     # partida humana: bounce real, giro contínuo, player_lag
make -C sim demo_sensor     # demo da partida com sensor (linhas [t=...] + VCD)
make -C sim demo            # demo da partida com ângulo manual
project/build.sh Angles-game-in-Verilog-for-DE10-Lite   # ou qualquer revisão acima
quartus_pgm -l              # confere o USB-Blaster II
quartus_pgm -m jtag -o "p;<arquivo>.sof"                # grava na placa
```

Os `.sof` prontos (na ordem smoke → sensor 3w/4w → manual → jogo sensor
3w/4w) estão em `entrega_lab/`, com roteiro em `entrega_lab/LEIA-ME_LAB.md`.

## Estrutura

- `rtl/` — `angles_game_top`, `game_fsm`, `score_calc`, `lfsr_rng`,
  `adxl345_ctrl`/`adxl345_spi_master`, `angle_calc` (CORDIC), `clk_tick_gen`,
  `sync_debounce_edge`, `bin2bcd`, `seg7_decoder`, `smoke_test_top`,
  `sensor_test_top`.
- `tb/` — testbenches autoverificáveis (`tb_sistema_sensor` é o de sistema,
  com o modelo comportamental `adxl345_model`; `tb_demo_humano` é a partida
  humana com bounce real de 20 ms, giro contínuo e confirmação com lag).
- `project/` — pinagem (`de10lite_pins.tcl`, fonte única), `.qsf` das
  revisões, `build.sh`/`program.sh`.
- `docs/` — CONTRATO, DISPLAY, EIXOS, GSENSOR_NOTAS, TESTE_SENSOR, relatórios.

## Depuração

1. Sintoma → `entrega_lab/DIAGNOSTICO.md` (tabela completa).
2. Volte um `.sof` na ordem do kit (smoke → sensor → manual → jogo): cada
   etapa isola placa × sensor × jogo.
3. Sensor: LEDR[1]=devid_ok e SW[4]=1 mostram o DEVID no teste do sensor;
   no jogo, SW[9] mostra par + ângulo ao vivo.
4. Em simulação: `make -C sim demo_sensor` imprime a partida linha a linha
   (`[t=...] ESTADO rodada N HEX=[...] LEDR=...`) e gera VCD;
   `make -C sim demo_humano` mostra WAIT_GEN, t_ds e erro de cada rodada
   com confirmação em movimento (prova do `player_lag`).
