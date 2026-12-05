# G-SENSOR (ADXL345) na DE10-Lite — notas do manual

Fonte: `docs/terasic/DE10-Lite_User_Manual.pdf` (Terasic, June 5, 2020).

## Ligação e interfaces (cap. 3.10, p.38-39)

- A placa traz o acelerômetro digital **ADXL345** (3 eixos, 16 bits em complemento de dois).
- O acesso pode ser por **SPI (3 e 4 fios)** ou **I2C**.
- `GSENSOR_CS_N` é a seleção de modo:
  - **alto** = modo I²C (`SPI idle`, comunicação I²C habilitada);
  - **baixo** = modo SPI (I²C desabilitado) / chip select SPI.
- `GSENSOR_SDO` também seleciona o endereço I²C:
  - **alto** = endereço de 7 bits 0x1D (0x3A escrita / 0x3B leitura);
  - **baixo** = endereço alternativo 0x53 (0xA6 escrita / 0xA7 leitura).
- Mais detalhes no datasheet do fabricante, pasta `\Datasheet\G-Sensor` do System CD.

### Pinagem (Tabela 3-13, p.39)

| Sinal | Pino FPGA | Função segundo o manual |
|---|---|---|
| GSENSOR_SDI | PIN_V11 | I2C serial data; SPI data input (4 fios); SPI data input/output (3 fios) |
| GSENSOR_SDO | PIN_V12 | SPI data output (4 fios); seleção de endereço I2C alternativo |
| GSENSOR_CS_n | PIN_AB16 | Seleção I2C/SPI (1 = I2C, 0 = SPI); chip select SPI |
| GSENSOR_SCLK | PIN_AB15 | Clock SPI (3 e 4 fios); clock serial I2C |
| GSENSOR_INT1 | PIN_Y14 | Interrupt pin 1 |
| GSENSOR_INT2 | PIN_Y13 | Interrupt pin 2 |

Padrão de I/O de todos: **3.3-V LVTTL**. O manual não documenta polaridade das
interrupções nem frequência máxima de SCLK (isso está no datasheet do ADXL345, não no
manual da placa).

## Demo do G-sensor (cap. 5.5, p.57)

- O manual descreve a demo como **SPI de 3 fios**.
- Antes de ler dados, o controlador seta o bit **SPI** no registrador
  **0x31 (DATA_FORMAT)**.
- O controlador lê o valor do **eixo X** para determinar a inclinação; os LEDs funcionam
  como um "nível de bolha" que sobe/desce conforme a placa inclina.
- Ferramenta: Quartus II v16.0.
- Arquivos citados no manual:
  - `\GSensor` (diretório do projeto);
  - `DE10_LITE_GSensor.sof` (bitstream);
  - `\GSensor\demo_batch\test.bat` (batch de gravação);
  - `\GSensor\demo_batch\DE10_LITE_GSensor.sof` (configuração FPGA).

O **System CD não está presente** no repositório (`docs/terasic/` só tem o manual), então
não foi possível listar os fontes da demo além do que o manual cita.
