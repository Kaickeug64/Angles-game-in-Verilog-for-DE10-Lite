# DIAGNÓSTICO — tabela sintoma → causa provável → ajuste

Os `.sof` do kit estão em ordem crescente de isolamento (1 smoke → 2 sensor
→ 3 jogo manual → 4 jogo com sensor). Ao primeiro sintoma, volte ao `.sof`
da etapa anterior: se ele funciona, o problema está na etapa seguinte.

| Sintoma | Causa provável | O que ajustar |
|---|---|---|
| Nenhum segmento acende (nem no smoke test) | Placa sem alimentação/cabo, JTAG não selecionado, ou gravação não concluída | Confira USB da DE10-Lite, `quartus_pgm -l`, Hardware Setup = USB-Blaster II; regrave o `1_smoke_test.sof`. Se o Programmer grava mas nada acende, tente outro cabo/porta USB. |
| LEDs não seguem as chaves (smoke test) | Gravação de outra revisão (o LEDR=SW só vale no smoke test) ou SW com mau contato | Regrave `1_smoke_test.sof`. No jogo, LEDR é barra de tempo/total — não segue SW mesmo (ver DISPLAY.md). |
| `devid_ok` apagado no teste do sensor (LEDR[1]) | Fiação SPI incompatível: a placa espera 4 fios (ou vice-versa) | Grave a **versão de 4 fios** (`2b_sensor_4fios.sof` / jogo `4b_...`) e repita. Se falhar nas duas, confira SW[4]=1 para ver o byte lido: `00`/`FF` fixos sugerem SDIO/SDO preso ou fase de SPI errada (recompilação; em simulação o protocolo fecha nos dois modos). |
| ax/ay/az parados (sensor_test, HEX não muda ao girar) | Sensor não inicializado (DEVID falhou e está em retry) ou placa deitada com sinal ~0 nos eixos escolhidos | Veja LEDR[1]/LEDR[2] e o DEVID com SW[4]=1; incline a placa ~45° e observe os três eixos (SW[1:0]). Se DEVID=E5 e valores congruos não mudam com a placa inclinada, gravar a outra variante de fiação. |
| Ângulo trocado (par errado: muda ao girar em outro eixo) | Par de eixos inadequado para o giro pretendido | SW[8:7]: 00=XY (giro no plano da placa), 01=XZ (pitch), 10=YZ (roll). Confira no modo calibração (SW[9]) o par exibido (`cXY`/`cXZ`/`cYZ`). |
| Ângulo espelhado (cresce para o lado errado / 180−θ) | Sentido de leitura invertido nesta montagem | SW[6] (flip): θ vira 180−θ. Recalibre com a placa na posição de 0° até ler ~0. |
| Ângulo deslocado 90° (lê 90 na posição de 0°) | Referência a/b trocada | SW[5] (rot90): usa (b,−a) no lugar de (a,b). Recalibre: posição de 0°→~0, oposta→~180. |
| Ângulo ruidoso / saltando | Vibração/transição manual da chave, placa em movimento (média de 16 amostras ameniza, não elimina); polo de magnitude no limiar ao deitar | Segure a placa firme; confira SW[9:5] estáveis (sem tocar as chaves durante a medida). Com o plano quase perpendicular à gravidade o visor mostra `---` (angle_valid=0) — esperado. |
| Botão dispara duas vezes (alvo gera duas vezes, confirma duas rodadas) | Toque rápido demais ou bounce além dos 20 ms de debounce; KEY[1] em FINAL também reinicia partida (comportamento previsto) | Pressione KEY de forma limpa (um clique por ação, sem encostar duas vezes). KEY[1] no FINAL inicia nova partida — não é defeito. |
| Jogo não avança (preso em PLAY/rodada) | KEY não reconhecido (pressão curta demais p/ o debounce) ou SW[0] não reiniciou | Use cliques mais longos (~0,5 s). SW[0] em qualquer transição reinicia para `PLAY`; KEY[1] a partir daí inicia. Se o smoke test (passo 1) também não responde a KEY (pontos decimais), volte à placa/cabo. |
| SHOW_TARGET/ROUND_RESULT durando ~2–3 s em vez de 3 s | `.sof` antigo (anterior à correção P6, que contava ticks de 1 s em fase livre) | Regrave o `.sof` atualizado deste kit: SHOW_TARGET e ROUND_RESULT contam 30 ticks de 100 ms desde a entrada no estado (exatos 3,0 s) e `t_ds` começa em 0 exato em PLAYING. |
| Pontuação estranha (muito baixa/alta sem errar) | Sensor: par/rot90/flip não calibrados, ou confirmar enquanto a placa ainda se move (vale o ângulo de ~150 ms atrás); jogo: timeout ou leitura do visor trocada | Isole com `3_jogo_manual.sof`: se a pontuação manual segue a tabela do CONTRATO, o jogo está OK e o ajuste é SW[8:7]/SW[5]/SW[6] no passo 2. Confirme com a placa parada no alvo. Lembre: algoritmo aceita T ou 180−T. |
| Tudo acende mas o alvo/ângulo não muda entre rodadas | RNG do alvo por rejeição (alvos podem repetir valores próximos por acaso) | Observe 2–3 partidas; em simulação a cobertura 0..180 foi provada. Se for idêntico sempre, SW[0] e recomece (semente do LFSR é fixa; a sequência só parece aleatória entre partidas pelo tempo entre cliques). |

| Primeiro ângulo ao girar inválido logo após o boot (LEDR[1]=devid ok, SW[1:0] ok) | Espera de wake-up pós-POWER_CTL insuficiente antes da 1ª leitura (datasheet Rev. E: ~11,1 ms a 100 Hz) | Correção P7-C1 já aplicada no RTL (`rtl/adxl345_ctrl.v`, `WARMUP_CYCLES`); se o lab ainda usar `.sof` antigo, regrave as revisões com sensor (2a/2b/4a/4b). |

## Checklist rápido por problema

1. **Não acende nada** → passo 1 (smoke) de novo; depois cabo/alimentação.
2. **Sensor não responde** → passos 2a/2b; DEVID com SW[4]=1 (`sensor_test`).
3. **Ângulo errado** → SW[8:7] (par), SW[5] (90°), SW[6] (espelho), com SW[9] de olho no visor.
4. **Jogo/pontuação estranhas com sensor OK no passo 2** → passo 3 (manual) isola jogo × sensor.
5. **Nada resolve** → recompilar do `projeto_fonte.zip` na versão do Quartus do laboratório e regravar (ver LEIA-ME_LAB.md).
