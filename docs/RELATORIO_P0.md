# Relatório — Tarefa P0: Pinagem real, constraints e base de build (ANGLE GAME, DE10-Lite)

## Pinos e fontes

`project/de10lite_pins.tcl` atribui todos os pinos a partir do **`.qsf` oficial do Golden Top**
(`for_example_restored/for_example.qsf`, gerado pelo Terasic System Builder).

Exemplos:

| Sinal | Pino |
|---|---|
| MAX10_CLK1_50 | P11 |
| KEY[0] / KEY[1] | B8 / A7 |
| SW[0..9] | C10, C11, D12, C12, A12, B12, A13, A14, B14, F15 |
| HEX0[0..7] | C14, E15, C15, C16, E16, D17, C17, D15 |
| HEX5[0..7] | J20, K20, L18, N18, M20, N19, N20, L19 |
| LEDR[0..9] | A8, A9, A10, B10, D13, C13, E14, D14, A11, B11 |
| GSENSOR_CS_N / SCLK / SDI / SDO | AB16 / AB15 / V11 / V12 |
| GSENSOR_INT[1] / INT[2] | Y14 / Y13 |

## Divergências manual / esquemático / demo

**Manual (P0b):** `docs/terasic/DE10-Lite_User_Manual.pdf` foi consultado com
`pdftotext -layout`. As tabelas 3-2 a 3-6 e 3-13 (p.24-29 e p.39) foram comparadas com o
Golden Top: **todos os pinos batem, nenhuma divergência**. A coluna "Manual" de
`docs/PINOS_VERIFICACAO.md` está preenchida.

**Esquemático:** o PDF do System CD **não está disponível** (`docs/terasic/` só tem o
manual). A coluna "Esquemático" permanece **PENDENTE** ("CD ausente") e nenhum pino foi
inventado. A demo do G-sensor também não está no repositório; o que o manual diz sobre ela
está em `docs/GSENSOR_NOTAS.md`.

Também registrado:

- `DEVICE` corrigido de `10M50DAF484C6GES` para `10M50DAF484C7G`.
- `CLOCK_50` renomeado para `MAX10_CLK1_50` no top (testbench ajustado).
- Polaridade: KEY ativo-baixo, HEX ativo-baixo, LEDR ativo-alto.
- GSENSOR_SDI = MOSI (saída do FPGA), GSENSOR_SDO = MISO (entrada).
- `GSENSOR_CS_N`: baixo = SPI, alto = I²C (ADXL345).

## Resultado dos builds (Quartus Prime Lite 25.1std, 10M50DAF484C7G)

| Revisão | Erros | 169085 | 10240 (latch) | Setup slack (ns) | Veredito |
|---|---:|---:|---:|---|---|
| `smoke_test` | 0 | **0** | 0 | +17.710 / +17.940 / +19.078 | **PASSA** |
| `Angles-game-in-Verilog-for-DE10-Lite` | 0 | **0** | 5 (score_calc) | -127.262 / -114.063 / -40.308 | **FALHA timing (esperado)** |

A revisão principal ainda falha o timing (e tem latches) por causa do `score_calc`
combinacional — a ser corrigido no P1.

A simulação (`make -C sim`) roda os 4 testbenches (`tb_angles_game_top`, `tb_bin2bcd`,
`tb_lfsr_rng`, `tb_score_calc`) no Icarus e todos passam.

## Gravar o smoke_test na placa

SOF gerado (P0b): `output_files/smoke_test.sof`

```
project/build.sh smoke_test
project/program.sh smoke_test
```

ou diretamente:

```
quartus_pgm -m jtag -o "p;output_files/smoke_test.sof"
```

## Observações de implementação

- `build.sh`/`program.sh` agora compilam **no lugar** quando o caminho absoluto do repositório
  é ASCII imprimível e sem espaços (`$HOME/projetos/angle_game` é). Se houver acento ou espaço,
  usam um diretório temporário único por repositório (`/tmp/opencode/qbuild_<hash-do-caminho>_<revisão>`)
  e copiam `.sof`/relatórios de volta para `output_files/`. O hash do caminho absoluto evita
  colisão entre builds simultâneos de worktrees diferentes. O script imprime o caminho final
  do `.sof`.

## Commits

- `dbe748e` pinagem DE10-Lite (Golden Top) + verificação de pinos
- `6d665e0` top: portas Terasic (MAX10_CLK1_50, GSENSOR_*) e constraints
- `5630ba0` revisão smoke_test: LEDR=SW, segmentos em rotação 4 Hz, dp por KEY
- `2d4bec5` scripts de build/programação e Makefile de simulação
