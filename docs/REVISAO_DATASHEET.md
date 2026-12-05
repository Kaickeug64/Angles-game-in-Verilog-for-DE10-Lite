# REVISAO_DATASHEET — conferência P6 contra o datasheet do ADXL345

## Resultado: PDF não presente — item pulado conforme a tarefa

- Verificado em 2026-12-05: `docs/terasic/ADXL345.pdf` **não existe**
  (`file docs/terasic/ADXL345.pdf` → "No such file or directory").
- `docs/terasic/` contém apenas `DE10-Lite_User_Manual.pdf` (PDF válido,
  74 páginas, segundo `file`). Não há outro PDF do ADXL345 no repositório
  (busca por `*adxl*` fora de `backup/` só encontra RTL/TBs), portanto
  `pdftotext -layout` não pôde ser aplicado ao datasheet.
- Sem o documento primário, **nenhum item abaixo é marcado OK por esta
  revisão**: afirmar conformidade com página/tabela sem tê-la lido seria
  repetir de memória exatamente o que a tarefa manda evitar. Nenhum
  arquivo RTL ou modelo do TB foi alterado por este item.

## Itens que ficam pendentes de conferência (quando o PDF estiver no repo)

Estado de cada item nos dois sentidos — o que o código atual faz (lido do
RTL/TB nesta sessão) e o que falta conferir no PDF (página/tabela):

| Item | Código atual (para conferir) | Estado |
|---|---|---|
| Mapa DATA_FORMAT (0x31), bits SPI/FULL_RES/RANGE | `rtl/adxl345_ctrl.v:77` escreve `0x48` em 3 fios (SPI=D6 + FULL_RES) e `0x08` em 4 fios; modelo comuta em `tb/adxl345_model.v:97` (`shift_in[5]`, D6) | NÃO VERIFICADO (sem PDF) |
| BW_RATE (0x2C) = 0x0A, POWER_CTL (0x2D) = 0x08, DEVID (0x00) = 0xE5 | `rtl/adxl345_ctrl.v:117-145` (comandos `0x31`/`0x80`/`0x2C`/`0x2D`/`0xF2`) | NÃO VERIFICADO (sem PDF) |
| Byte de comando: bit R/W (D7), bit MB (D6), endereço (D5:D0) | `rtl/adxl345_ctrl.v` monta `0x80` (DEVID, MB=0) e `0xF2` (rajada, MB=1); `tb/adxl345_model.v:84-87` decodifica igual | NÃO VERIFICADO (sem PDF) |
| Timing SPI: tCS, tCS,DIS, SCLK máx., setup/hold, setup/hold de CS | `rtl/adxl345_spi_master.v`: SCLK 1,92 MHz (HALF_CYCLES=13), estado PRE de 200 ns antes de CS cair (`:117-139`); medido em P5: tCS,DIS mínimo 260 ns | NÃO VERIFICADO (sem PDF) |
| Polaridade/fase (CPOL=1/CPHA=1): dado muda na descida, amostrado na subida | `rtl/adxl345_spi_master.v:154-188`; modelo `tb/adxl345_model.v:71-115` faz o mesmo | NÃO VERIFICADO (sem PDF) |
| Mudança de direção do SDIO em 3 fios | `rtl/adxl345_spi_master.v:159-165` (`sdi_oe` cai na descida que abre a fase de leitura); top resolve o inout em `rtl/angles_game_top.v:268` | NÃO VERIFICADO (sem PDF) |
| Escala full-resolution (LSB/g) e justificativa | Premissa de 256 LSB/g em `docs/EIXOS.md:16-19` e `MAG_MIN=128` em `rtl/angle_calc.v` | NÃO VERIFICADO (sem PDF) |
| Ordem dos bytes / little-endian e extensão de sinal | `rtl/adxl345_spi_master.v:174` (byte0 em [7:0]); `rtl/adxl345_ctrl.v:183-185` (DATAX0..DATAZ1) | NÃO VERIFICADO (sem PDF) |

## Observação

As correções P5-C1 (bit SPI = D6), P5-C3 (tCS,DIS ≥ 150 ns) etc. foram
justificadas em `docs/REVISAO_P5.md` com referências externas ao datasheet
citadas naquele documento; esta revisão P6 **não** as reconfirma nem as
refuta — apenas registra que a fonte primária exigida pela tarefa
(`docs/terasic/ADXL345.pdf`) não está no repositório. Ao adicioná-la,
rodar `pdftotext -layout docs/terasic/ADXL345.pdf` e preencher a coluna
de estado item a item com página/tabela antes de declarar OK/DIVERGE.
