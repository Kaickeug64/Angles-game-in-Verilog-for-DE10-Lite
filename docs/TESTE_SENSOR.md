# TESTE_SENSOR — checklist de bancada (ADXL345, DE10-Lite)

Revisões de teste do sensor (`sensor_test_3wire` e `sensor_test_4wire`),
geradas sem placa disponível: tudo foi provado em simulação
(`make -C sim`, TBs `tb_adxl345_spi`, `tb_adxl345_ctrl`, `tb_angle_calc`)
e o que só a bancada decide está corrigível por chave ou por troca de .sof.
Mapa de chaves/LEDs/displays: cabeçalho de `rtl/sensor_test_top.v`;
convenção de ângulo: `docs/EIXOS.md`.

## Antes de gravar

```bash
make -C sim                                            # 7 TBs, PASS
project/build.sh sensor_test_3wire                     # gera output_files/sensor_test_3wire.sof
project/build.sh sensor_test_4wire                     # gera output_files/sensor_test_4wire.sof
```

## Passo a passo no laboratório

1. **Grave primeiro o .sof de 3 fios** (é o modo da demo da Terasic,
   manual p.57): `project/program.sh sensor_test_3wire`
2. **LEDR[1] aceso = DEVID ok** (byte lido = 0xE5). LEDR[0] = init terminada.
   Se LEDR[2] (sensor_error) estiver aceso, a init falhou e está retentando
   sozinha a cada ~100 ms — pode gravar outro .sof sem reiniciar a placa.
3. **Confira o DEVID em hexadecimal:** SW[4]=1 → HEX5 mostra `d`, HEX1..0
   mostram `E5`. (Com SW[4]=0 volta ao modo decimal.)
4. **Placa deitada, face para cima:** SW[1:0]=10 (az) → HEX3..0 ≈ **256**
   (sinal em HEX4; −256 indica +Z para baixo nesta montagem — ver EIXOS.md).
   SW[1:0]=00/01 (ax/ay) → perto de 0. LEDR[9] alterna ~10×/s (amostras).
5. **Ângulo ao vivo:** SW[1:0]=11 → HEX3..0 = angle_live (0..180), HEX5=`L`.
   Gire a placa devagar: o valor muda de forma contínua e volta ao mesmo
   valor na mesma posição. LEDR[3] (angle_valid) deve estar aceso com a
   placa inclinada no plano selecionado e apagar com o plano perpendicular
   à gravidade (nesse caso o display mantém o último valor — é o esperado).
6. **Escolha o plano e calibre o zero** (docs/EIXOS.md): SW[8:7] =
   00/01/10 escolhe o par XY/XZ/YZ; SW[5] desloca a referência 90°;
   SW[6] espelha (θ→180−θ). Posição que deve ser 0° → ajustar até ler ~0.
7. **Se LEDR[1] nunca acender com o .sof de 3 fios:** grave o de 4 fios
   (`project/program.sh sensor_test_4wire`) e repita os passos 2–6.
   Na variante de 4 fios, DATA_FORMAT é gravado com 0x08 (sem o bit SPI);
   na de 3 fios, com 0x18 (manual p.57: a demo seta o bit SPI de 0x31).
8. **Se o DEVID mostrar outro valor** (SW[4]=1): anotar o byte exibido —
   `00`/`FF` constantes sugerem SDIO/SDO preso ou fase de SPI errada
   (recompilação; ver limitações em EIXOS.md). Valor oscilante sugere
   mau contato/placa não alimentada.

## O que cada LED deve dizer

| LED | significado |
|---|---|
| LEDR[0] | init_done (DATA_FORMAT+DEVID+BW_RATE+POWER_CTL ok) |
| LEDR[1] | devid_ok (DEVID lido = 0xE5) — **o sinal principal de que o SPI casou** |
| LEDR[2] | sensor_error (DEVID errado ou timeout; retentativa automática) |
| LEDR[3] | angle_valid (gravidade com magnitude ≥ ~0,5 g no plano SW[8:7]) |
| LEDR[9] | alterna a cada amostra (~100 Hz) — pisca rápido demais p/ ver; apaga = parado |

## Caminhos dos .sof

- `output_files/sensor_test_3wire.sof` — **primeiro** a gravar.
- `output_files/sensor_test_4wire.sof` — plano B se LEDR[1] não acender.
