# PINOS VERIFICAÇÃO — ANGLE GAME (DE10-Lite)

**Projeto:** Angles-game-in-Verilog-for-DE10-Lite
**Fonte primária dos pinos:** `for_example_restored/for_example.qsf`
(Golden Top gerado pelo Terasic System Builder, em
`/home/kaick/Área de trabalho/UFLA/2semestre/LabCircuitosDigitais/for_example_restored/`)
e `DE10_LITE_Golden_Top.v` (mesma pasta / `ESTUDOS_PROGRAMAÇÃO/Verilog/Projeto 1/`).

**Verificação independente:** `docs/terasic/DE10-Lite_User_Manual.pdf` (Terasic, June 5, 2020),
tabelas 3-2 (clock, p.24), 3-3 (push-buttons, p.25), 3-4 (switches, p.26), 3-5 (LEDs, p.27),
3-6 (7-segmentos, p.28-29) e 3-13 (acelerômetro, p.39).

## Situação da verificação independente

O **manual** está disponível em `docs/terasic/DE10-Lite_User_Manual.pdf` e foi conferido
(`pdftotext -layout`): **todos os pinos do Golden Top batem com o manual, nenhuma divergência**.

O **esquemático em PDF** do System CD **não está disponível** (só o manual está em
`docs/terasic/`). Portanto a coluna "Esquemático" permanece **PENDENTE**; nenhum pino foi
inventado e a regra "se não conseguir confirmar um pino, PARE nele" continua valendo para
essa coluna.

## Tabela de pinos

| Sinal | Golden Top (.qsf) | Manual (tabela) | Esquemático (PDF) | Status |
|---|---|---|---|---|
| MAX10_CLK1_50 | PIN_P11 | PIN_P11 | CD ausente | MANUAL OK; esquema PENDENTE |
| KEY[0] | PIN_B8 | PIN_B8 | CD ausente | MANUAL OK; esquema PENDENTE |
| KEY[1] | PIN_A7 | PIN_A7 | CD ausente | MANUAL OK; esquema PENDENTE |
| SW[0] | PIN_C10 | PIN_C10 | CD ausente | MANUAL OK; esquema PENDENTE |
| SW[1] | PIN_C11 | PIN_C11 | CD ausente | MANUAL OK; esquema PENDENTE |
| SW[2] | PIN_D12 | PIN_D12 | CD ausente | MANUAL OK; esquema PENDENTE |
| SW[3] | PIN_C12 | PIN_C12 | CD ausente | MANUAL OK; esquema PENDENTE |
| SW[4] | PIN_A12 | PIN_A12 | CD ausente | MANUAL OK; esquema PENDENTE |
| SW[5] | PIN_B12 | PIN_B12 | CD ausente | MANUAL OK; esquema PENDENTE |
| SW[6] | PIN_A13 | PIN_A13 | CD ausente | MANUAL OK; esquema PENDENTE |
| SW[7] | PIN_A14 | PIN_A14 | CD ausente | MANUAL OK; esquema PENDENTE |
| SW[8] | PIN_B14 | PIN_B14 | CD ausente | MANUAL OK; esquema PENDENTE |
| SW[9] | PIN_F15 | PIN_F15 | CD ausente | MANUAL OK; esquema PENDENTE |
| HEX0[0..7] | C14 E15 C15 C16 E16 D17 C17 D15 | C14 E15 C15 C16 E16 D17 C17 D15 | CD ausente | MANUAL OK; esquema PENDENTE |
| HEX1[0..7] | C18 D18 E18 B16 A17 A18 B17 A16 | C18 D18 E18 B16 A17 A18 B17 A16 | CD ausente | MANUAL OK; esquema PENDENTE |
| HEX2[0..7] | B20 A20 B19 A21 B21 C22 B22 A19 | B20 A20 B19 A21 B21 C22 B22 A19 | CD ausente | MANUAL OK; esquema PENDENTE |
| HEX3[0..7] | F21 E22 E21 C19 C20 D19 E17 D22 | F21 E22 E21 C19 C20 D19 E17 D22 | CD ausente | MANUAL OK; esquema PENDENTE |
| HEX4[0..7] | F18 E20 E19 J18 H19 F19 F20 F17 | F18 E20 E19 J18 H19 F19 F20 F17 | CD ausente | MANUAL OK; esquema PENDENTE |
| HEX5[0..7] | J20 K20 L18 N18 M20 N19 N20 L19 | J20 K20 L18 N18 M20 N19 N20 L19 | CD ausente | MANUAL OK; esquema PENDENTE |
| LEDR[0..9] | A8 A9 A10 B10 D13 C13 E14 D14 A11 B11 | A8 A9 A10 B10 D13 C13 E14 D14 A11 B11 | CD ausente | MANUAL OK; esquema PENDENTE |
| GSENSOR_CS_N | PIN_AB16 | PIN_AB16 | CD ausente | MANUAL OK; esquema PENDENTE |
| GSENSOR_SCLK | PIN_AB15 | PIN_AB15 | CD ausente | MANUAL OK; esquema PENDENTE |
| GSENSOR_SDI | PIN_V11 | PIN_V11 | CD ausente | MANUAL OK; esquema PENDENTE |
| GSENSOR_SDO | PIN_V12 | PIN_V12 | CD ausente | MANUAL OK; esquema PENDENTE |
| GSENSOR_INT[1] | PIN_Y14 | PIN_Y14 | CD ausente | MANUAL OK; esquema PENDENTE |
| GSENSOR_INT[2] | PIN_Y13 | PIN_Y13 | CD ausente | MANUAL OK; esquema PENDENTE |

## Polaridade e direção

| Sinal | Polaridade / direção | Fonte |
|---|---|---|
| KEY | Ativo-baixo (pressionado = 0); entrada | Golden Top `.v`: `input [1:0] KEY` |
| HEX | Ativo-baixo (0 acende); saída; bit[7] = ponto decimal ativo-baixo | `seg7_decoder.v` |
| LEDR | Ativo-alto; saída | Golden Top `.v`: `output [9:0] LEDR` |
| GSENSOR_CS_N | Saída (FPGA -> ADXL345). CS_N baixo seleciona SPI; alto = I2C | ADXL345: CS alta = I2C (manual p.39) |
| GSENSOR_SCLK | Saída (clock SPI mode 3) | ADXL345 SPI |
| GSENSOR_SDI | MOSI — entrada do ADXL345 (saída do FPGA). Golden Top declara `inout` | Golden Top `.v` |
| GSENSOR_SDO | MISO — saída do ADXL345 (entrada do FPGA). Golden Top declara `inout` | Golden Top `.v` |
| GSENSOR_INT[2:1] | Entrada (interrupções do sensor) | Golden Top `.v`: `input [2:1]` |

### Seleção SPI/I2C pelo CS_N
O manual (p.39) confirma: `GSENSOR_CS_N` alto = modo I²C; baixo = modo SPI. Com
`GSENSOR_SDO` alto o endereço I²C de 7 bits é 0x1D (0x3A escrita / 0x3B leitura); com
`GSENSOR_SDO` baixo é 0x53 (0xA6 escrita / 0xA7 leitura). O pull-up/strap físico da placa
continua **PENDENTE** de verificação no esquemático (CD ausente).

## Divergências conhecidas entre o repositório e o CONTRATO (não de pinagem)

- `DEVICE`: contrato/referência `10M50DAF484C7G`; o `.qsf` original usava
  `10M50DAF484C6GES`. Corrigido para `10M50DAF484C7G`.
- `CLOCK_50` renomeado para `MAX10_CLK1_50` no top; testbench ajustado.
- Portas `GSENSOR_*` adicionadas ao top (`CS_N=1`, `SCLK=1`, `SDI/SDO` alta impedância,
  `INT[2:1]` entrada). A lógica do jogo não foi alterada.

## Resultado dos builds (Quartus Prime Lite 25.1std, `10M50DAF484C7G`)

| Revisão | Erros | 169085 | 10240 (latch) | Timing setup | Veredito |
|---|---:|---:|---:|---|---|
| `smoke_test` | 0 | 0 | 0 | +17.710 / +17.940 / +19.078 ns | **PASSA** |
| `Angles-game-in-Verilog-for-DE10-Lite` | 0 | 0 | 5 (score_calc) | -127.262 / -114.063 / -40.308 ns | **FALHA timing (esperado)** |

A revisão principal falha timing por causa do `score_calc` combinacional (a ser
corrigido no P1). Os latches `10240` também são do `score_calc` original.

## Gravar na placa (smoke_test)

```
project/build.sh smoke_test
project/program.sh smoke_test
```
ou diretamente:
```
quartus_pgm -m jtag -o "p;output_files/smoke_test.sof"
```
