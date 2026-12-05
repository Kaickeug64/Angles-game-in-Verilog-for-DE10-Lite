# EIXOS — convenção física do ângulo do sensor

Convenção definida por este documento (ramo sensor), conforme exigido pelo
`docs/CONTRATO.md` §4. Fontes: Manual do usuário DE10-Lite (Terasic, 5 jun
2020) — cap. 3.10 e Tabela 3-13 (p.39) para a ligação do ADXL345, cap. 2.5
(p.14) para a faixa ±2g do painel, cap. 5.5 (p.57) para a demo; e
`docs/GSENSOR_NOTAS.md`. O manual **não** declara, em texto, qual borda física
da placa corresponde a +X/+Y do chip — por isso a convenção abaixo é definida
em termos dos **eixos do sensor**, e as chaves SW[8:7]/SW[5]/SW[6] existem
para casar essa convenção com a montagem real no laboratório.

## O que o sensor mede

O ADXL345 lê a aceleração específica (16 bits, complemento de dois): um eixo
apontando para **cima** (contra a gravidade) lê **+1 g**; apontando para baixo
lê −1 g. No modo full-resolution ±2g a sensibilidade é ≈256 contagens/g
(3,906 mg/LSB), então com a placa **deitada, face para cima: az ≈ +256** e
ax ≈ ay ≈ 0 (se a bancada mostrar az ≈ −256 deitada, o chip está montado com
o +Z para baixo; ver "Correção por chaves").

## Definição do ângulo

Seja (a, b) o par de eixos selecionado por SW[8:7] (depois da média móvel):
`theta = |atan2(b, a)|`, em graus inteiros de 0 a 180 (o sinal é descartado —
o jogo aceita T ou 180−T, CONTRATO §3).

| theta | posição física do par (a, b) |
|---|---|
| 0°   | eixo **a** apontando direto para baixo (a ≈ +1 g, b ≈ 0) |
| 90°  | eixo **b** apontando direto para baixo (b ≈ +1 g, a ≈ 0) |
| 180° | eixo **a** apontando direto para cima (a ≈ −1 g) |

O ângulo **cresce** girando a placa a partir de "a para baixo" em direção a
"b para baixo" (nos dois sentidos de giro o valor dobrado é o mesmo).

### Pares de eixos (SW[8:7] = axis_sel)

| SW[8:7] | par (a, b) | giro físico medido | valid≈0 quando… |
|---|---|---|---|
| 00 | X, Y | no plano da placa (giro em torno de Z) | placa deitada (gravidade em Z) |
| 01 | X, Z | pitch (giro em torno de Y) | gravidade perpendicular ao plano XZ |
| 10 | Y, Z | roll (giro em torno de X) | gravidade perpendicular ao plano YZ |
| 11 | X, Y (reservado = 00) | idem 00 | idem 00 |

`angle_valid` = 1 só quando a magnitude média no plano ≥ MAG_MIN (128
contagens ≈ 0,5 g); com o plano quase perpendicular à gravidade o ângulo é
indefinido e o módulo mantém o último valor válido.

## Correção de montagem por chaves (sem recompilar)

Como a orientação física dos eixos do chip na placa não está no manual, o
laboratório ajusta com SW[8:7] + SW[5] + SW[6] (debounce de 20 ms):

- **SW[8:7]** escolhe qual eixo da placa é a "dobradiça" do giro (par acima).
- **SW[5] (sw_rot90)** troca o par (a,b) por (b,−a): desloca a referência em
  90°. Ex.: com o par XY, "0° = X para baixo" vira "0° = Y para baixo".
- **SW[6] (sw_flip)** espelha o resultado: θ → 180−θ. Ex.: "a para baixo"
  (0°) passa a ler 180°, e vice-versa.

Efeito das quatro combinações sobre três posições de referência do par:

| posição física | normal | SW[5]=1 | SW[6]=1 | SW[5]=1 e SW[6]=1 |
|---|---|---|---|---|
| a para baixo | 0° | 90° | 180° | 90° |
| b para baixo | 90° | 0° | 90° | 0° |
| a para cima | 180° | 90° | 0° | 90° |

Procedimento de calibração em bancada: colocar a placa na posição que deve
ser **0°** no jogo (borda de referência para baixo), olhar o HEX com
SW[1:0]=11 (angle_live); se não ler ~0, ligar SW[5] e/ou SW[6] e/ou trocar
SW[8:7] até ler 0 nessa posição e ~180 na posição oposta. Isso cobre
qualquer rotação/espelhamento de montagem, porque as 12 combinações
(3 pares × 4) geram todas as escolhas de eixo-zero e de sentido no plano.

## Onde divergi da demo/manual (e por quê)

1. **Duas variantes SPI (3 e 4 fios) em vez de só a 3 fios da demo.**
   O manual (cap. 5.5, p.57) diz que a demo usa SPI de 3 fios, mas a
   Tabela 3-13 (p.39) documenta GSENSOR_SDI da Terasic como MOSI em 4 fios e
   SDIO em 3 fios, e o cap. 3.10 diz que o chip acessa por SPI de 3 **e** 4
   fios. Sem placa para testar, gerei as duas revisões Quartus
   (`sensor_test_3wire` primeiro; `sensor_test_4wire` como plano B).
2. **DATA_FORMAT escrito antes do DEVID.** A demo seta o bit SPI de
   DATA_FORMAT (0x31) antes de ler dados (p.57). No power-on o chip está em
   4 fios, então em 3 fios a primeira escrita em DATA_FORMAT (0x48) é o que
   comuta o SDIO; só depois as leituras voltam em SDIO. Escrever o DEVID
   antes simplesmente não funcionaria em 3 fios. (O modelo de simulação
   reproduz essa comutação.)
3. **DEVID checado (0xE5) e init completa.** A demo só lê o eixo X como
   "nível de bolha" (p.57); aqui lemos DEVID, gravamos BW_RATE=0x0A (100 Hz),
   POWER_CTL=0x08 (medir) e lemos os 3 eixos em rajada de 6 bytes, com
   watchdog e retentativa periódica da init em caso de erro.
4. **SCLK = 1,92 MHz (≤ 2 MHz), modo 3 (CPOL=1, CPHA=1).** O manual não
   documenta frequência nem polaridade/fase (GSENSOR_NOTAS); o modo 3 é o do
   ADXL345 (datasheet citado no manual), e 2 MHz é o teto seguro para os dois
   modos de fiação. **Risco residual:** se a fase real for outra, o DEVID
   falha nas duas variantes — nesse caso é recompilação, não chave.
5. **Polling a ~100 Hz, sem interrupções.** O manual não documenta polaridade
   das INT1/INT2 (p.39); GSENSOR_INT fica sem uso nesta etapa.
6. **Média móvel, CORDIC, magnitude mínima e lag de 150 ms** não existem na
   demo: são exigências do jogo (CONTRATO §4), implementados em
   `angle_calc`.
