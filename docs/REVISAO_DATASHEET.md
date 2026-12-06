# REVISAO_DATASHEET — conferência P7 contra o datasheet do ADXL345

## Item 0 — Pré-requisito: PDF válido

- `file docs/terasic/ADXL345.pdf` → `PDF document, version 1.4, 40 page(s)`
  (**PDF VÁLIDO** — contra a revisão P6, que registrou a ausência do documento,
  este arquivo passou a existir no repositório; `ls docs/terasic/` o lista junto
  ao manual DE10-Lite).
- Conforme exigido, a extração foi feita com `pdftotext -layout
  docs/terasic/ADXL345.pdf` (texto resultante em `/tmp/opencode/ADXL345.txt`,
  2573 linhas) e a conferência seguiu a partir daí.
- **Revisão do documento: Rev. E** (histórico: 4/10/Rev.0→A, 11/10/A→B, 5/11/B→C,
  2/13/C→D, 6/15/D→E).

## Resultado: conferência item a item (datasheet Rev. E)

Para cada item da tarefa, o que o datasheet (Rev. E, via `pdftotext -layout`)
afirma foi confrontado com o RTL (`rtl/adxl345_*`, `rtl/angle_calc.v`) e com o
modelo comportamental do testbench (`tb/adxl345_model.v`, escrito a partir do
datasheet — não é cópia do RTL). Status por item:

| # | Item | Status | Fonte datasheet (pág./tabela/figura) | RTL (arquivo:linha) | Modelo/TB (arquivo:linha) | Observação |
|---|---|---|---|---|---|---|
| 1 | Registradores e bits (DEVID/BW_RATE/POWER_CTL/DATA_FORMAT/DATAX0..DATAZ1) | **OK** | Tabela 19 p.23; Reg. Definitions p.24–27; Tabelas 20/21 p.26–27 | `rtl/adxl345_ctrl.v:76-77` (DATA_FORMAT 0x48/0x08), `:117-145` (0x31/0x80/0x2C/0x2D/0xF2), `:183-185` (leitura rajada) | `tb/adxl345_model.v:37-51` (get_reg DEVID/DATAx0..DATAZ1), `:69-99` (decode byte/3 fios) | DEVID 0xE5 ✓; BW_RATE 0x0A = 100 Hz, LOW_POWER=0 ✓; POWER_CTL 0x08 (MEASURE=1, SLEEP=0) ✓; DATA_FORMAT 0x48 = SPI(0x40)+FULL_RES(0x08)+RANGE(0x00)=±2 g, JUSTIFY=0 ✓; dados twos complement, DATAx0=LSB/DATAx1=MSB ✓ |
| 2 | Byte de comando SPI (R/W, MB, endereço 6 bits) | **OK** | p.15 (Serial Communications); Fig. 37/38/39 | `rtl/adxl345_spi_master.v:24` (bit7=R/W, bit6=MB, bits5:0=addr); `rtl/adxl345_ctrl.v` (0x80/0x31/0x2C/0x2D/0xF2) | `tb/adxl345_model.v:84-87` (is_read ← D7; rd_addr ← {D5..D0}; MB auto-incrementa) | Montagem do byte e rajada MB=1 a partir de 0x32 (DATAX0) conferem ✓ |
| 3 | Temporização SPI (SCLK máx., tCS,DIS, setup/hold, CPOL/CPHA, instante de amostragem) | **OK** (pós-P5-C3) | Tabela 10 p.16; CPOL=1/CPHA=1 no texto p.15; Fig. 37–39 | `rtl/adxl345_spi_master.v:69-70,90-91,117-139 (ST_PRE),131-135,140-148,154-188`; SCLK 1,92 MHz (HALF_CYCLES=13) | `tb/adxl345_model.v:71-115`; `tb/tb_adxl345_spi.v:131` | fSCLK 1,92 MHz ≤ 5 MHz ✓; tCS,DIS ≥ 150 ns (ST_PRE 200 ns, P5-C3) ✓; setup/hold 5 ns, tSDO 40 ns ✓; data na descida / amostra na subida ✓ |
| 4 | SPI de 3 fios (SDIO bidirecional, último bit de endereço, entrada via DATA_FORMAT.SPI) | **OK** (pós-P5-C1) | p.15 (Serial Communications); Fig. 34/35/39; recomendação SDO 10 kΩ p.15 | `rtl/adxl345_ctrl.v:76-77,116-121`; `rtl/adxl345_spi_master.v:11-12,55,76,97,159-165` | `tb/adxl345_model.v:4-5,69,105-118` | SPI bit D6=1 → 3 fios (p.15/26); master dirige na fase de TX, escravo na fase de RX; após último bit de endereço a liberação para o escravo ocorre (`sdi_oe`) ✓; primeiro comando (escrita de DATA_FORMAT) sai antes do switch, depois leituras em SDIO ✓ |
| 5 | Seleção SPI/I2C pelo CS e SDO/ALT ADDRESS em SPI | **OK** | p.15 (Serial Communications/CS), Fig. 36–39; I2C p.18 (Fig. 40, endereços 0x1D/0x53) | `rtl/adxl345_spi_master.v:30,95,97-98`; `rtl/angles_game_top.v:268` | `tb/adxl345_model.v:35` (`sel = ~cs_n`) | CS alto = I2C, CS baixo = SPI; CS low no início, high no fim ✓; endereço SPI no byte de comando (SDO só como MISO em 4 fios) ✓ |
| 6 | Formato dos dados (2's comp., 16 bits, little-endian, full-res, justificativa) | **OK** | p.4 (Tabela 1: ±2 g full-res = 256 LSB/g, 3,9 mg/LSB); p.26–27 (FULL_RES/Justify/DATAx0..DATAZ1) | `rtl/adxl345_ctrl.v:183-185` (ax<=spi_rx[15:0], byte0=LSB); `rtl/angle_calc.v:34` (MAG_MIN=128 ≈ 0,5 g) | `tb/adxl345_model.v:42-47` | Twos complement, DATAx0=LSB/DATAx1=MSB, JUSTIFY=0 → right-justified com sign extension, FULL_RES → 256 LSB/g @ ±2 g ✓ |
| 7 | Tempo de partida após ligar e após POWER_CTL; taxa de saída (BW_RATE) | **DIVERGE** (corrigido na P7) | Tabela 1 p.4; nota 7 p.4–5 (turn-on/wake-up ≈ 11,1 ms a 100 Hz, τ+1,1 ms) | `rtl/adxl345_ctrl.v:19-20` (POR_CYCLES=500000 → 10 ms), `:176-181` (1ª rajada IMEDIATA após POWER_CTL/MEASURE) | `tb/adxl345_ctrl.v:28-56` | **DIVERGÊNCIA**: o wake-up do sensor após entrar em measurement (POWER_CTL.MEASURE) leva ~11,1 ms (τ+1,1 ms, τ=10 ms @ BW_RATE 0x0A=100 Hz); o RTL lia imediatamente após o comando. Corrigido na P7 (commit de correção abaixo). |

## Correções P5 aplicadas (contexto)

- **P5-C1** (CRÍTICO, commit `65d6d58`): bit SPI do DATA_FORMAT — 3 fios usam `0x48`
  (D6=1); modelo e TBs atualizados. Itens 1/4 passaram a conferir.
- **P5-C2** (CRÍTICO, commit `7e7682b`): CORDIC `prep_y` no quadrante a<0,b<0.
- **P5-C3** (CRÍTICO, commit `88356d8`): tCS,DIS ≥ 150 ns via estado `ST_PRE`.

## Correção aplicada na P7 (fechamento do item 7)

- **P7-C1** — commit `<hash>`: o controlador do ADXL345 passou a aguardar o
  wake-up do sensor após o comando `POWER_CTL` (bit MEASURE=1) antes de
  disparar a primeira rajada (`STEP_WARM` → `WARMUP_CYCLES`). O datasheet
  exige ~11,1 ms (τ+1,1 ms, τ=10 ms) antes da primeira leitura válida a 100 Hz;
  antes a leitura era imediata após o comando.
- Após a correção: `make -C sim` (12 TBs) passa; builds das revisões afetadas
  (principal, `game_sensor_4wire`, `sensor_test_3wire`, `sensor_test_4wire`)
  compilam com slack ≥ 0, 0 erros/latches/critical warnings.
