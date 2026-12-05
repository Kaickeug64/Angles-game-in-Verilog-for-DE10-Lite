# REVISAO_P5 — Revisão crítica independente (ANGLE GAME, DE10-Lite)

Escopo: `docs/CONTRATO.md`, `docs/GSENSOR_NOTAS.md`, `docs/EIXOS.md`,
`docs/DISPLAY.md`, `README.md`, manual DE10-Lite (`pdftotext -layout`,
cap. 3.10/Tabela 3-13 p.39, cap. 5.5 p.57), todo `rtl/` e os testbenches de
`tb/`. `backup/` não foi tocado. Nenhum código foi alterado antes deste
relatório; as correções dos itens CRÍTICO estão listadas no fim (uma por
commit, com `make -C sim` e os builds afetados após cada uma).

Referências externas independentes usadas para não repetir as suposições do
modelo do TB: datasheet ADXL345 Rev. G (Analog Devices) — em especial a
Tabela 34 (DATA_FORMAT: D7 SELF_TEST, **D6 SPI**, D5 INT_INVERT, D4 = 0,
D3 FULL_RES, D2 JUSTIFY, D1:D0 RANGE), a Tabela 10 (timing SPI, incl.
tCS,DIS ≥ 150 ns) e o texto "Data is updated on the falling edge of SCLK
and should be sampled on the rising edge"; driver Linux `adxl345.h`
(`ADXL345_DATA_FORMAT_SPI_3WIRE = BIT(6)`, LOW_POWER = BIT(4),
MEASURE = BIT(3)).

Classificação: **CRÍTICO** = quebra na placa; **IMPORTANTE** = degrada;
**MENOR** = cosmético/documental/risco residual baixo.

## Tabela de achados

| ID | Sev. | Onde (arquivo:linha) | Achado |
|---|---|---|---|
| P5-C1 | CRÍTICO | `rtl/adxl345_ctrl.v:77` (comentário `:7`); `tb/adxl345_model.v:96-97` (comentário `:4`) | Bit SPI do DATA_FORMAT errado: código escreve `0x18` (D4=1) em 3 fios; o real é **D6=0x40**, valor correto `0x48`. O modelo repete o mesmo erro (`shift_in[3]` = D4), por isso o TB passa e a placa não comutaria para SDIO. |
| P5-C2 | CRÍTICO | `rtl/angle_calc.v:120` | Pré-rotação do CORDIC para x<0, y<0 devolve `sb` em vez de `sa`: todo o quadrante (a<0, b<0) lê **135° constante**. Confirmado por simulação independente. |
| P5-C3 | CRÍTICO | `rtl/adxl345_spi_master.v:166-187` + `rtl/adxl345_ctrl.v:113-150` | CS alto por só **60 ns** entre transações back-to-back da init (datasheet exige tCS,DIS ≥ 150 ns). Medido com monitor independente nos pinos. O modelo não fiscaliza esse tempo. |
| P5-I1 | IMPORTANTE | `rtl/angles_game.sdc:11-22`, `rtl/sensor_test.sdc:12-22` | `set_false_path` de KEY/SW/GSENSOR_INT/HEX*/LEDR **ignorados** pelo Quartus (Warning 332174/332049 nos logs de build: faltam os `[*]` de buses/vetores; coleções vazias). Só CS_N/SCLK (escalares) funcionam. Na principal também faltam GSENSOR_SDI/SDO. |
| P5-I2 | IMPORTANTE | `rtl/clk_tick_gen.v:39-40,59` + `rtl/game_fsm.v:98-100,112-118` | SHOW_TARGET e ROUND_RESULT duram **2–3 s** (não 3 s): `sec_cnt` conta eventos do `tick_1s` livre, cuja fase em relação à entrada no estado é arbitrária. O TB injeta ticks em fase e esconde isso. |
| P5-M1 | MENOR | `rtl/angles_game_top.v:500-501` | Calibração com SW[8:7]=11 mostra "XZ", mas o par real é XY (11 reservado = XY): letra errada só no display de calibração. Divergência com `docs/DISPLAY.md:48` e `docs/EIXOS.md:43`. |
| P5-M2 | MENOR | `rtl/seg7_decoder.v:49-51`; `docs/DISPLAY.md:8-19` | Tabela de caracteres do DISPLAY.md omite os códigos 19 ('E'), 20 ('X'), 21 ('Z'). O padrão de 'X' (`7'h36`, só verticais) é pouco legível como X no display de calibração. |
| P5-M3 | MENOR | `docs/EIXOS.md:70,85,94`; `docs/TESTE_SENSOR.md:29,40-41` | EIXOS manda olhar o ângulo com `SW[1:0]=11` (vale no `sensor_test_top`; no jogo é SW[9]); cita `DATA_FORMAT (0x18)` (ver P5-C1); afirma teto de 2 MHz (datasheet: 5 MHz — escolha conservadora, segura). TESTE_SENSOR diz LEDR[9] "~10×/s" (real: alterna a ~100 Hz; o próprio `:55` se contradiz). |
| P5-M4 | MENOR | `rtl/game_fsm.v:187-189` | No timeout a pontuação usa `player_lag` (como na confirmação), não o ângulo vivo do instante final como dizem CONTRATO §3 e README. Só importa se a placa estiver em movimento nos últimos 150 ms. |
| P5-M5 | MENOR | `rtl/angles_game_top.v:62`; `rtl/sensor_test_top.v:38`; `rtl/smoke_test_top.v:23-24` | `por_cnt` usa inicialização na declaração (`= 0`), o que contraria a letra do CONTRATO §1 ("sem `initial`"); é o valor de power-up do MAX10 e os builds não reclamam. O smoke_test nem reset tem (`cnt_rot`/`seg_idx` só power-up 0, sem TB). |
| P5-M6 | MENOR | `rtl/angles_game_top.v:248`; `rtl/adxl345_spi_master.v:51,145-148` | SDI/SDO não passam por sincronizador 2FF (exceção ao CONTRATO §1 "toda entrada externa"): são saídas síncronas do escravo (mudam na descida do SCLK gerado pelo FPGA, setup ≥ 220 ns até a amostragem) — justificável, mas não é o que o contrato literal diz. GSENSOR_INT, SW[1] e SW[4] não são usados no jogo (Warnings 15610 esperados). |
| P5-M7 | MENOR | `tb/adxl345_model.v:88-99`; `tb/tb_sistema_sensor.v:51` | O modelo ignora o bit MB (auto-incrementa sempre) — inócuo nos padrões usados (leitura única de 1 byte; rajada com MB=1). O TB de sistema usa `SPI_HALF_CYCLES=1` ⇒ SCLK de 25 MHz em simulação, acima do máximo de 5 MHz do chip (só simulação). |
| P5-M8 | MENOR | `output_files/*.sta.summary` | Hold no corner rápido com só +0,148 ns de slack (setup +4,847 ns OK) na revisão principal. Positivo, mas apertado. |
| P5-M9 | MENOR | `rtl/angles_game_top.v:523-524` | Divisões combinacionais `time_ds/10` e `total/100` para os LEDR (constantes; o Quartus sintetiza e o timing fecha). O CONTRATO proíbe divisão combinacional no cálculo de pontuação, não aqui. |
| P5-M10 | MENOR | `rtl/angles_game_top.v:269`; `docs/PINOS_VERIFICACAO.md:19` | Em 3 fios o SDO do chip fica sem pull (FPGA em Z). O datasheet recomenda pull-up/down de 10 kΩ nesse pino; a AN-1077 diz que pode ficar desconectado. O esquemático da placa não está no repo para confirmar se há pull na trilha. |

## Verificação item a item

### 1. SPI 3 fios (tri-state, bordas, frequência, modelo × datasheet)

- Bordas corretas para CPOL=1/CPHA=1: repouso com SCLK alto
  (`rtl/adxl345_spi_master.v:69-70,90-91`), MOSI muda na descida
  (`:131-135`), MISO/SDIO amostrado na subida (`:140-148`), igual ao
  datasheet ("updated on the falling edge, sampled on the rising edge").
  O modelo (`tb/adxl345_model.v:72,105`) faz o mesmo — aqui o modelo foi
  de fato escrito a partir do datasheet, não é circular.
- SCLK: `HALF_CYCLES=13` ⇒ meio-período de 13 ciclos × 20 ns = 260 ns,
  período 520 ns = **1,92 MHz** (máx. do chip: 5 MHz), duty 50/50.
  Medido no TB (`tb/tb_adxl345_spi.v:131`) e re-medido aqui.
- Turnaround em 3 fios: o `sdi_oe` cai junto com a borda de descida que
  abre a fase de leitura (`rtl/adxl345_spi_master.v:136-139`), ou seja,
  um meio-período (260 ns) antes da primeira subida em que o escravo já
  apresentou o MSB (tSDO máx. 40 ns). Monitor independente não achou
  contenção (`oe=1` com o modelo dirigindo) em nenhum ciclo de 1 ns.
  A contenção transitória teórica FPGA×escravo é de poucos ns na prática
  (o FPGA libera o pino no mesmo edge que lança a descida; o escravo só
  dirige depois de ver a descida no pino + tSDO).
- Tempos medidos por monitor independente (só pinos, init completa em
  3 fios): tDELAY (CS↓→SCLK↓) = 260 ns ≥ 5 ns; tQUIET (última subida→CS↑)
  = 260 ns ≥ 5 ns; setup SDI ≥ 260 ns ≥ 5 ns. **Única violação: tCS,DIS
  (P5-C3).** O modelo nunca fiscaliza tempos mínimos/máximos — todos os
  testes temporais do TB são funcionais, não de datasheet.
- Não há clock dummy entre comando e dados em leitura 3 fios no
  datasheet (Fig. 39: endereço seguido dos bits de dados), e o RTL
  também não gera nenhum (`rx_len` conta a partir do byte seguinte ao
  comando) — correto; o modelo idem.
- Pino SDO do chip em 3 fios: ver P5-M10.

### 2. Sequência de init do ADXL345

Ordem e comandos conferidos byte a byte contra o datasheet
(`rtl/adxl345_ctrl.v:116-145`):

| Passo | Comando | Confere? |
|---|---|---|
| DATA_FORMAT (0x31) primeiro (comuta 3 fios) | cmd `0x31` (R/W=0, MB=0, end. 0x31), dado `0x08`/`0x18` | ordem e comando OK; **valor 3 fios errado (P5-C1)** |
| DEVID (0x00) = 0xE5 | cmd `0x80` (R/W=1, MB=0, end. 0) | OK (`:123`) |
| BW_RATE (0x2C) = 0x0A (100 Hz, normal power) | cmd `0x2C`, dado `0x0A` | OK (`:129-130`; D4 LOW_POWER=0, rate 1010 = 100 Hz) |
| POWER_CTL (0x2D) = 0x08 (measure) | cmd `0x2D`, dado `0x08` | OK (`:135-136`; D3 MEASURE=1) |
| Rajada DATAX0..DATAZ1 | cmd `0xF2` (R/W=1, **MB=1**, end. 0x32), 6 bytes | OK (`:141-144`) |

- Formato dos 16 bits: `ax <= spi_rx[15:0]` com DATAX0 em [7:0] (LSB) e
  DATAX1 em [15:8] (MSB) (`rtl/adxl345_spi_master.v:34`,
  `rtl/adxl345_ctrl.v:183-185`) — little-endian, extensão de sinal pela
  atribuição bit-a-bit para registradores `signed` (`:28`). Correto.
- O erro P5-C1 é exatamente do tipo "modelo repete o RTL": o modelo
  comuta para 3 fios com D4 (`tb/adxl345_model.v:97`, `shift_in[3]` =
  bit D4 do byte escrito — comentário `:4` diz "bit SPI (0x10)"), e os
  TBs esperam `0x18` (`tb/tb_adxl345_spi.v:162`,
  `tb/tb_adxl345_ctrl.v:114`). No chip real `0x18` mantém 4 fios:
  respostas sairiam no SDO (ignorado em 3 fios, `miso_bit` seleciona só
  SDIO em `:51`), a leitura de DEVID veria a linha liberada e a
  retentativa (`ST_RETRY`, `:212-221`) repetiria a mesma escrita errada
  para sempre. As revisões de 4 fios não são afetadas (0x08 está certo).
- Retry/timeout: watchdog de 2 ms por transação com `abort`
  (`:190-196`), retentativa da init a cada 100 ms — estrutura correta;
  só não salva quem erra sempre igual (P5-C1/P5-C3).

### 3. Valores brutos, MAG_MIN e placa deitada

- Full-resolution ±2 g (D3=1, RANGE=00): sensibilidade típica de
  256 LSB/g (3,9 mg/LSB), dados right-justified com extensão de sinal
  (D2 JUSTIFY=0 nos valores usados). `MAG_MIN=128` (`rtl/angle_calc.v:34`)
  = 0,5 g sobre a **média** de 16 amostras — coerente, com margem sobre
  o ruído (poucos LSB após a média).
- Placa deitada face para cima (az≈+256, ax≈ay≈0): XY ⇒ magnitude ≈ 0
  < 128 ⇒ `angle_valid=0` (mantém último válido, `rtl/angle_calc.v:233-234`);
  XZ ⇒ |(ax,az)| ≈ 256 ≥ 128, ângulo ≈ 90° válido; YZ ⇒ |(ay,az)| ≈ 256,
  ≈ 90° válido. Conforme o caso, como pede o item. O TB de sistema
  cobre XY-deitada (`tb/tb_sistema_sensor.v:296`) e XZ
  (`:325-326`); YZ só via `tb_angle_calc.v:177-181` (vetor sintético).
- A média usa `>>>4` (divisão por 16 com piso): viés de até ~1 LSB na
  média — desprezível em ângulo (< 0,2°), registrado apenas por rigor.

### 4. CORDIC: quadrantes, ganho, saturação, fronteiras

- Tabela `atan(2^-i)` conferida em graus×256 (`rtl/angle_calc.v:84-95`):
  todos os valores batem com o arredondado (45,00°→11520; 26,565°→6801;
  14,036°→3593; 7,125°→1824; …). 12 iterações ⇒ erro residual < 0,03°.
- Ganho: em modo vectoring o ganho (≈1,647) cancela no ângulo; as
  magnitudes (≤ ~724 LSB × 2^8 × 1,647 ≈ 3×10^5) estão longe de estourar
  os 32 bits (`cord_x/y`, `:142`). Sem saturação necessária — e sem
  saturação implementada (ok para a faixa real do sensor).
- Fronteiras nos quadrantes corretos: (a>0,b=0)→0°; (a=0,|b|)>0→90°;
  (a<0,b=0)→180° (`prep` com `sb>=0`, `:108-120,132`); continuidade em
  0°/180° pelo dobramento `|z|` (`:159`) confirmada por simulação.
- **Quadrante a<0, b<0 (P5-C2)**: a pré-rotação por +90° deveria ser
  `(x,y) → (−y, x)`; o código faz `(−y, y)` — `prep_y` devolve `sb`
  (`:120`) em vez de `sa`. Resultado: `prep_x` e `prep_y` dependem só de
  `b`, o vetor rotacionado é sempre −45° e o resultado é sempre
  `|−90°−45°| = 135°`, qualquer que seja `a`. Evidência (simulação
  independente, mesma célula de `tb_angle_calc`): (−252,−44) → 135
  (esperado ≈170); (−255,−4) → 135 (≈179); (−16,−256) → 135 (≈94);
  (−181,−181) → 135 (coincide, mascara o bug). Perto de 180° por esse
  lado o salto não é 180→0, é **179→135** ao cruzar b=0⁻.
- Por que o TB não viu: a varredura (`tb/tb_angle_calc.v:122-125`) só
  gera `sin ≥ 0` (b ≥ 0) e os casos de `sw_rot90`/`sw_flip`/XZ/YZ
  também têm b ≥ 0 ou saem do quadrante defeituoso (verificado um a um:
  `:150-168,172-181`). Nenhum vetor com (a<0, b<0) é alimentado.
- Impacto no jogo: girar a placa no sentido oposto (ex.: pitch além de
  90° para o outro lado, ou giro no plano XY além de 180°) cai no
  quadrante defeituoso — o display trava em 135 e alvos >135° por esse
  lado ficam inalcançáveis (o jogador só encontra o ângulo cruzando
  para o outro sentido de giro). Com `sw_rot90=1` o quadrante defeituoso
  se desloca (cai em (a>0,b<0) original), não desaparece.

### 5. Reset de ligação (power-on)

- A cadeia sai do reset na gravação: `por_cnt` conta até saturar e
  `rst` é síncrono ao mesmo clock (`rtl/angles_game_top.v:62-66`);
  todos os blocos `always @(posedge clk)` têm ramo de reset, inclusive
  os arrays de histórico/lag (`rtl/angle_calc.v:209-216` com reset em
  laço — não dependem de power-up).
- Ressalva P5-M5: o valor inicial do `por_cnt` vem da declaração
  (`= 12'd0`), não de reset — é um valor de power-up do MAX10 (0) que o
  Quartus aceita sem warning, mas contraria a letra do CONTRATO §1.
  Se esse registrador acordasse em outro valor, o efeito seria só
  encurtar o reset (o pior caso, acordar em 0xFFF, é mascarado pelo
  power-up 0 de todos os demais registradores).
- `sync_debounce_edge` durante o reset copia a entrada para
  `stable_reg/prev` (`rtl/sync_debounce_edge.v:31-34`): ligar com
  SW[0] ou tecla já acionados não gera borda espúria ao soltar o reset.
- `sw_restart` (SW[0]) zera FSM, ângulo manual e alternância de display
  (`rtl/game_fsm.v:134-146`, `rtl/angles_game_top.v:188-190,369-370`),
  mas não o sensor/ângulos/RNG/ticks — coerente com "zera tudo" no
  sentido do jogo (CONTRATO §2).

### 6. Entradas reais (debounce, bordas, chaves durante a partida)

- Debounce de 20 ms: `DEBOUNCE_COUNT` = 50 000 × 20 = 1 000 000 ciclos
  (`rtl/sync_debounce_edge.v:21`) com exigência de nível estável por
  todo o contador (`:41-50`) — glitch curto não muda `stable_reg`
  (coberto por `tb/tb_sync_debounce_edge.v:99-109` em tempo comprimido).
  As placas KEY ainda têm Schmitt trigger no hardware (manual, Tabela
  3-3) — proteção em profundidade.
- SW[0] "qualquer transição": `any_edge = rising|falling` sobre o nível
  debounced (`:57-59`) gera exatamente um pulso de 1 ciclo por transição
  debounced; a FSM trata `sw_restart` em qualquer estado
  (`rtl/game_fsm.v:81-84,128-129`).
- KEY[0]+KEY[1] juntos: debouncers independentes; a FSM só consome
  `key_gen` em IDLE/FINAL e `key_confirm` em PLAYING
  (`rtl/game_fsm.v:91-122`) — simultâneos são ignorados no outro papel,
  sem travar (o `scoring`/`done` da pontuação não depende das teclas).
- Ruído em SW[9:5] durante a partida: cada chave tem seu debounce de
  20 ms (`rtl/angles_game_top.v:157-177`); SW[9] só troca o mux do
  display sem tocar a FSM (coberto em `tb/tb_sistema_sensor.v:400-406`);
  SW[8:7]/SW[5]/SW[6] só são capturados no instante de cada amostra
  (`rtl/angle_calc.v:311-314`) — uma troca no meio da partida
  muda a referência do ângulo por projeto (calibração por chaves), não
  quebra estado algum.
- Metastabilidade de SW/KEY: 2 FF + exigência de 1 000 000 de ciclos
  estáveis antes de `stable_reg` mudar — margem enorme (mais o false
  path pretendido no SDC, que na prática está ignorado: P5-I1, sem
  consequência funcional graças à estrutura).

### 7. Display (ativo-baixo, DP, caracteres, supressão de zeros)

- Ativo-baixo e ponto decimal: `seg[6:0] = ~pat`, `seg[7]` = DP ativo
  baixo (`rtl/seg7_decoder.v:57-58`); o top liga `dp_on=0` nos 6
  decoders (`rtl/angles_game_top.v:515-520`) ⇒ DP sempre apagado
  (corroborado pelo Warning 13410 "HEX[7] stuck at VCC" nos builds).
- Padrões conferidos segmento a segmento (bit6=g … bit0=a): dígitos
  0–9 corretos; 'A'=`7'h77` (sem d), 'P'=`7'h73`, 'L'=`7'h38`,
  'Y'=`7'h6E` (f,g,d,c,b — legível), 'r'=`7'h50` (g,e), 'S'=`7'h6D` (=5,
  assumido no DISPLAY.md:54-55), 'c'=`7'h58` (g,e,d), '-'=`7'h40` (só g).
  Todos legíveis; ressalva só para 'X' (P5-M2).
- Supressão de zeros: em ROUND_RESULT-pontos e FINAL o dígito da
  unidade é sempre atribuído (`rtl/angles_game_top.v:444-446,479-481`)
  — 0 aparece como "0", 57 como "57", e **1000 aparece com os 4 dígitos**
  porque `sc_th/to_th != 0` atribui os quatro (`:432-436,467-471`).
  `bin2bcd` confere 0/99/100/180/1000/9999 (`tb/tb_bin2bcd.v:54-67`).

### 8. Pontuação (conta manual × `score_calc`, média final)

Referência manual: `P=(1−err/45)²` (0 se err≥45),
`Tf=1−max(0,t−1)/9`, `W=0,85+0,15·Tf`, `Score=1000·P·W` arredondado.
Saída real de `score_calc` (TB independente em /tmp, mesmo procedimento
do `tb_score_calc.v`):

| # | (T, P, t_ds) | err | t | Manual | `score_calc` |
|---|---|---|---|---|---|
| 1 | (100,100,10) | 0 | 1 s | P=1, W=1 → **1000** | 1000 |
| 2 | (100,100,100) | 0 | 10 s | P=1, W=0,85 → **850** | 850 |
| 3 | (90,135,10) | **45** | 1 s | P=0 → **0** | 0 |
| 4 | (90,100,50) | 10 | 5 s | P=0,604938, W=0,933333 → 564,61 → **565** | 565 |
| 5 | (90,120,0) | 30 | 0 s | P=0,111111, W=1 → 111,11 → **111** | 111 |
| 6 | (77,77,55) | 0 | 5,5 s | W=0,925 → **925** | 925 |
| 7 | (30,150,20) | 0 (suplementar) | 2 s | W=0,983333 → 983,33 → **983** | 983 |
| 8 | (90,46,10) | 44 | 1 s | P=(1/45)² → 0,49 → **0** | 0 |

- Limites: err=45 ⇒ tabela P=0 (`rtl/score_calc.v:78`) e escala 0 mesmo
  com arredondamento; t=1 s (tds=10) ⇒ W=65536 (fator 1,0, `:91`);
  t=10 s (tds=100) ⇒ W=55706 ≈ 0,85·65536 (`:181`). Err=0 com t≤1 s dá
  exatamente 1000 (o pipeline `((P·W·1000)+2^31)>>32` com P=W=65536
  produz 1000 sem erro de truncamento, `:365`).
- Média das 3 rodadas: `(soma·21846)>>16` (`rtl/game_fsm.v:57-58`).
  Verificação exaustiva em Python para todas as somas 0..3000:
  **nenhuma divergência** de `soma//3` (o recíproco sobe ≤0,031 e nunca
  cruza um inteiro). `total` só é atribuído na saída da 3ª rodada
  (`game_fsm.v:198-200`), com `sum_scores` já incluindo a rodada 3.
- O TB do projeto já varre err 0..45 × t_ds 0..100 contra o mesmo
  modelo (`tb/tb_score_calc.v:101-120`) — esta seção confere a conta,
  não só o TB.

### 9. Timing / constraints (.sdc, domínios de clock, metaestabilidade)

- Há um único domínio interno (50 MHz, `create_clock` em
  `rtl/angles_game.sdc:6` — aplicado, sem warning). Não há clock
  cruzado interno: SCLK (1,92 MHz) é saída por cesto de contagem do
  mesmo clock, não clock de outro domínio; o escravo é síncrono a ela.
- O problema é que os `set_false_path` de entrada/saída lenta **não
  pegaram** (P5-I1): `[get_ports KEY]` etc. não casa com portas vetor
  (`KEY[1:0]`, `SW[9:0]`, `HEXn[7:0]`, `LEDR[9:0]`) sem o curinga `[*]`;
  o Quartus avisou 332174/332049 em todas as revisões e seguiu. Só
  `GSENSOR_CS_N`/`GSENSOR_SCLK` (escalares, `:23-24`) foram cobertos —
  a saída SCLK está false-pathed como pretendido.
- Consequência prática hoje: nenhuma quebra (a estrutura 2FF+debounce
  de KEY/SW dispensa o waiver; os caminhos internos fecham com
  setup +4,847 ns / hold +0,148 ns no corner rápido — P5-M8). Mas o
  relatório de timing **não** cobre o que os autores pensaram cobrir,
  e um caminho de saída longo passaria despercebido. Na revisão
  principal faltam ainda GSENSOR_SDI/SDO (a de sensor cobre SDI,
  `rtl/sensor_test.sdc:25`, mas não SDO).
- Metaestabilidade: SW/KEY passam por 2 FF + debounce de 1M de ciclos
  (seguro de sobra). SDO/SDI não têm sincronizador, mas também não são
  assíncronos: o escravo só muda a saída na descida do SCLK que o
  próprio FPGA gera; o registrador de amostragem captura na subida
  seguinte lançada 260 ns depois (tSDO ≤ 40 ns) — setup real ≥ 220 ns,
  sem janela de metaestabilidade em operação normal. Fora de transação
  o pino pode flutuar, mas não é amostrado (ver P5-M6/M10).
- Registradores sem reset: só `por_cnt` (power-up 0, P5-M5) e os do
  smoke_test. Todo o resto tem reset síncrono e o `rst` é gerado por
  registrador do mesmo clock (liberação síncrona, sem recovery
  problemático).

### 10. Divergências de documentação × código

- `docs/CONTRATO.md` §3 "SHOW_TARGET (3 s)" / README "fica 3 s no visor"
  × comportamento real 2–3 s (P5-I2). §3 "timeout trava o ângulo do
  instante final" × uso do `player_lag` (P5-M4). §1 "sem `initial`" ×
  declaração-inicialização (P5-M5) e "toda entrada externa por 2FF" ×
  exceção SPI (P5-M6).
- `docs/DISPLAY.md`: tabela de caracteres sem 19/20/21 (P5-M2); linha 48
  diz par XY para SW[8:7]=11, o display mostra XZ (P5-M1). O restante
  (layout por estado, fórmula dos LEDR `:61-62`, supressão com unidade
  sempre visível `:52-53`) bate com o código.
- `docs/EIXOS.md`: valor `0x18` (P5-C1), procedimento com SW[1:0] de
  outro top (P5-M3), teto de SCLK de 2 MHz (P5-M3). A convenção de eixos
  em si (sinais de 1 g, tabela de pares, efeito de SW[5]/SW[6]) bate com
  `rtl/angle_calc.v` — inclusive o `11 = XY reservado` do cálculo, que
  só o display de calibração contradiz.
- `docs/GSENSOR_NOTAS.md`: confere com o manual (ADXL345, SPI 3/4 fios,
  CS alto = I²C, endereços I²C por SDO, pinagem da Tabela 3-13, demo
  3 fios com bit SPI de 0x31 antes de ler) — nenhuma divergência.
- `README.md`: bate com o código nos controles, layout, parâmetros
  (MAG_MIN, LAG, tempos), revisões e números de recursos/slack
  (4 370 LEs / +4,847 ns conferem com os relatórios atuais). As únicas
  divergências são as herdadas de P5-I2/P5-M4 ("3 s", "timeout com o
  ângulo atual").
- `docs/TESTE_SENSOR.md`: bate no essencial (ordem 3fios→4fios, DEVID,
  az≈256 deitada); divergências menores em P5-M3 (0x18 e LEDR[9]).

## O que passou (verificado, sem achado)

- Bordas CPOL=1/CPHA=1, SCLK de 520 ns, setup/hold/tDELAY/tQUIET dentro
  do datasheet; turnaround SDIO com 260 ns de margem; sem dummy clock
  indevido (item 1, exceto P5-C3).
- Comandos da init (endereços, R/W, MB), BW_RATE/POWER_CTL, ordem
  DATA_FORMAT→DEVID, little-endian e extensão de sinal (item 2, exceto
  P5-C1).
- MAG_MIN=128 ≈ 0,5 g coerente com 256 LSB/g full-res ±2 g; placa
  deitada: XY inválido, XZ/YZ válidos a ~90° (item 3).
- Tabela do CORDIC, ganho, fronteiras 0/90/180 nos quadrantes com
  b ≥ 0 ou a ≥ 0; `angle_valid` segurando o último valor (item 4,
  exceto P5-C2).
- Saída do reset de power-on; nenhum registrador (fora P5-M5) depende
  de valor que só exista em simulação (item 5).
- Debounce de 20 ms efetivo, um pulso por transição de SW[0], teclas
  simultâneas e ruído em SW[9:5] não quebram a FSM (item 6).
- HEX ativo-baixo, DP sempre apagado, caracteres P/L/A/Y/r/S/c/−
  legíveis, unidade nunca suprimida, 1000 com 4 dígitos (item 7).
- Pontuação: 8 pares conferidos à mão (incl. err=45, t=1 s, t=10 s);
  média por recíproco exata para todas as somas 0..3000 (item 8).
- Um único domínio de clock interno; SCLK como saída contada do mesmo
  clock; sincronização de SW/KEY com margem enorme (item 9, exceto
  P5-I1).
- Pinagem do projeto confere com a Tabela 3-13 do manual (verificação
  independente já registrada em `docs/PINOS_VERIFICACAO.md`).

## Correções aplicadas (somente CRÍTICO, uma por commit)

Relatório inicial commitado em `96bf164` antes de qualquer correção.
(Entre o relatório e a primeira correção, um merge externo resolveu um
conflito de README em `8f06f52` — sem relação com esta revisão.)

1. **P5-C1** — commit `65d6d58`
   ("rtl: DATA_FORMAT bit SPI=D6 (0x48) em 3 fios (corrige modelo/TBs)"):
   `rtl/adxl345_ctrl.v` (0x18→0x48), `tb/adxl345_model.v` (comuta com
   D6: `shift_in[5]`), expectativas em `tb/tb_adxl345_spi.v` e
   `tb/tb_adxl345_ctrl.v`, e o valor citado em `docs/EIXOS.md` e
   `docs/TESTE_SENSOR.md`. Após a correção: `make -C sim` 11/11 PASS;
   builds `Angles-game-in-Verilog-for-DE10-Lite` e `sensor_test_3wire`
   VEREDITO PASSOU (slack ≥ 0).
2. **P5-C2** — commit `7e7682b`
   ("rtl: CORDIC prep_y no quadrante x<0,y<0 (sa em vez de sb) +
   regressao QIII"): `rtl/angle_calc.v:120` e casos de regressão do
   quadrante (a<0, b<0) em `tb/tb_angle_calc.v`. Verificado também com
   TB independente: varredura −180°..180° completa confere (ex.:
   (−252,−44)→170, (−255,−4)→179, (−16,−256)→94). `make -C sim` 11/11
   PASS; builds da principal e de `sensor_test_3wire` PASSOU.
3. **P5-C3** — commit `88356d8`
   ("rtl: SPI master impoe tCS,DIS>=150ns (estado PRE antes de CS
   cair)"): novo estado `ST_PRE` (10 ciclos = 200 ns de CS alto antes
   de cada transação, com o start já capturado) em
   `rtl/adxl345_spi_master.v`. Monitor independente nos pinos após a
   correção: mínimo de CS alto entre transações = **260 ns** ≥ 150 ns
   (demais tempos inalterados). `make -C sim` 11/11 PASS; builds
   principal, `game_sensor_4wire` e `sensor_test_3wire` PASSOU.

Regeneração final do kit: build de `sensor_test_4wire` também PASSOU e
os .sof das quatro revisões afetadas (principal, `game_sensor_4wire`,
`sensor_test_3wire`, `sensor_test_4wire`) foram copiados para
`entrega_lab/4a_*.sof`, `4b_*.sof`, `2a_*.sof` e `2b_*.sof`
respectivamente; `entrega_lab/projeto_fonte.zip` foi regenerado a
partir da árvore final. `1_smoke_test.sof` e `3_jogo_manual.sof` não
mudaram (não instanciam sensor/angle_calc). Slack final da revisão
principal: setup +4,653 ns (pior corner), hold +0,148 ns (rápido),
sem 169085/latches. Os itens IMPORTANTE e MENOR **não** foram
corrigidos, conforme a regra desta tarefa.
