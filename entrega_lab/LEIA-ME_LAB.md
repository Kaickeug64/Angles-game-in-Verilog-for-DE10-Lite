# LEIA-ME — kit de laboratório ANGLE GAME (DE10-Lite)

Kit gerado **sem placa disponível**: toda a lógica foi provada em simulação
(`make -C sim`, 12 testbenches, incluindo o sistema completo com modelo do
ADXL345 em 3 e 4 fios e a partida humana com bounce real do debounce de
20 ms — `make -C sim demo_humano`) e as 6 revisões compilaram no Quartus
com timing atendido (slack ≥ 0, Unconstrained Paths = 0). SHOW_TARGET e
ROUND_RESULT duram exatos 3,0 s desde a entrada no estado. O que só a
bancada decide está corrigível por chave (SW) ou por troca de `.sof` —
a ordem abaixo isola cada dúvida numa etapa.

A conferência contra o datasheet do ADXL345 (documento **Rev. E**, presente em
`docs/terasic/ADXL345.pdf`) foi feita na revisão **P7**
(`docs/REVISAO_DATASHEET.md`): itens 1–6 conferidos **OK** (DEVID 0xE5, BW_RATE
0x0A = 100 Hz, POWER_CTL 0x08, DATA_FORMAT 0x48, byte SPI R/W+MB+addr, timing
SPI, SPI 3 fios, formato dos dados) e o item 7 (espera de wake-up antes da 1ª
leitura) **corrigido** — o controlador agora aguarda ~11,1 ms pós-`POWER_CTL`
(`WARMUP_CYCLES`) antes da primeira rajada.

## Ambiente usado para gerar os .sof

- Quartus Prime **25.1std.0 Build 1129** (Lite Edition), device
  **10M50DAF484C7G** (MAX 10 10M50DAF484C7G, placa DE10-Lite).
- Programação via **USB-Blaster II** (JTAG) — ver "Como gravar" abaixo.

## Como gravar um .sof

### Pelo Quartus Programmer (GUI)

1. Abra o Quartus Programmer (`quartus_pgm` ou pelo menu Tools ▸ Programmer).
2. Clique em **Hardware Setup** e selecione o cabo **USB-Blaster II**
   conectado à DE10-Lite (botão da placa ligada na USB).
3. Clique em **Add File…** e escolha o `.sof` desta pasta.
4. Marque **Program/Configure** e clique em **Start**. Aguarde a barra
   concluir sem erros (o LED de configuração da placa pisca durante a gravação).

### Por linha de comando

```bash
quartus_pgm -l                                   # lista os cabos JTAG (confira o USB-Blaster II)
quartus_pgm -m jtag -o "p;1_smoke_test.sof"      # grava o .sof (p = program/configure)
```

### Se o Quartus do laboratório for outra versão

Os `.sof` gravam pelo Programmer **independentemente da versão do Quartus**
(é um bitstream JTAG para o mesmo device). Se mesmo assim a gravação falhar
(cabo não reconhecido, versão muito antiga sem suporte ao device, etc.):
descompacte `projeto_fonte.zip` desta pasta, abra o projeto
(`Angles-game-in-Verilog-for-DE10-Lite.qpf`) no Quartus do laboratório e
recompile a revisão desejada (menu ou `project/build.sh <revisão>`), o que
gera um `.sof` novo em `output_files/` para gravar em seguida.

## Ordem exata dos testes

### Passo 1 — `1_smoke_test.sof` (placa e cabo OK?)

Grave e confira: **LEDR[9:0] = SW[9:0]** (mova as chaves) e os 6 displays
acendem **um segmento por vez em rotação a ~4 Hz**; o ponto decimal de HEX0
acende com KEY[0] pressionado e o de HEX1 com KEY[1]. Se algo não bater,
veja `DIAGNOSTICO.md` antes de continuar (problema é placa/cabo, não o jogo).

### Passo 2a — `2a_sensor_3fios.sof` (sensor em 3 fios, SDIO)

Revisão de teste do ADXL345 (`sensor_test_3wire`), independente do jogo
(checklist completo em `docs/TESTE_SENSOR.md`):

1. **LEDR[1] aceso = DEVID ok** (byte lido = 0xE5). LEDR[0] = init terminada.
   Se LEDR[2] (sensor_error) estiver aceso, a init falhou e retenta sozinha.
2. SW[4]=1 → HEX5 mostra `d`, HEX1..0 mostram `E5` em hexadecimal.
3. Placa deitada, face para cima: SW[1:0]=10 (az) → HEX3..0 ≈ **256**;
   SW[1:0]=00/01 (ax/ay) → perto de 0. LEDR[9] alterna a cada amostra.
4. SW[1:0]=11 → HEX3..0 = ângulo ao vivo (0..180), HEX5=`L`. Gire a placa:
   o valor muda de forma contínua e repetível.
5. Calibre o zero: SW[8:7] escolhe o par XY/XZ/YZ; SW[5] desloca 90°;
   SW[6] espelha (θ→180−θ) — posição que deve ser 0° tem de ler ~0
   (convenção em `docs/EIXOS.md`).

### Passo 2b — `2b_sensor_4fios.sof` (só se o 2a não casar)

Se LEDR[1] **nunca** acender com o .sof de 3 fios, grave este (4 fios,
MOSI/MISO) e repita os passos 2a.1–2a.5. O modo que casar decide qual
`.sof` de jogo usar no passo 4 (4a = 3 fios, 4b = 4 fios).

### Passo 3 — `3_jogo_manual.sof` (jogo sem sensor)

O jogo completo com ângulo pelas chaves — isola o sensor de qualquer
problema de jogo (layout em `docs/DISPLAY.md`):

1. SW[0] (qualquer transição) → displays mostram `PLAY` (HEX3..0).
2. KEY[1] (pressionar) → `r1 ----`; após 1 ciclo o alvo aparece 3 s
   (HEX2..0); depois `PLAYING`: alvo em HEX5..3, ângulo vivo em HEX2..0,
   barra de tempo nos LEDR (um LED apaga por segundo).
3. SW[3] desce e SW[2] sobe o ângulo (1° a cada 40 ms; começa em 90).
   KEY[0] confirma → `ROUND_RESULT` alterna ângulos/pontuação a cada 1 s.
4. São 3 rodadas; ao final `Sc` + total (média) em HEX5..0 e barra de LEDR
   proporcional ao total. Sem confirmar em 10 s: timeout (usa o ângulo
   de ~150 ms antes, como na confirmação, com fator de tempo zero).

### Passo 4a/4b — jogo com sensor (3 fios / 4 fios, conforme o passo 2)

Grave `4a_jogo_sensor_3fios.sof` se o passo 2a casou, senão
`4b_jogo_sensor_4fios.sof`. Controles (iguais ao passo 3, exceto o ângulo):

- **KEY[1]** = gerar alvo • **KEY[0]** = confirmar • **SW[0]** = reiniciar
  (em qualquer estado).
- **SW[9]** = modo calibração: em qualquer estado os displays mostram
  `c` + par de eixos (ex.: `cXY060`) sem alterar o jogo.
- **SW[8:7]** = par de eixos (00=XY, 01=XZ, 10=YZ) • **SW[5]** = rot90 •
  **SW[6]** = flip (os mesmos ajustes do passo 2 já calibrados).
- Inclua a placa até o ângulo vivo (HEX2..0 em PLAYING) bater o alvo
  (HEX5..3) e confirme com KEY[0] — a pontuação usa o ângulo de ~150 ms
  antes do clique para compensar o movimento da mão.
- Placa deitada (gravidade fora do plano): o ângulo mostra `---` e o LEDR
  segue a barra de tempo; ao confirmar vale o último ângulo válido, e ao
  inclinar os dígitos voltam.

## O que NÃO foi provado sem placa (checagem rápida no passo 2/4)

- Se a fiação real do SDIO/SDO casa com 3 ou 4 fios (decidido nos passos 2a/2b).
- Fase/polaridade real do SPI do chip (se o DEVID falhar nas duas variantes,
  é recompilação — ver `DIAGNOSTICO.md`).
- Orientação física dos eixos do chip na montagem (corrigida por SW[8:7]/SW[5]/SW[6]).
- O PDF do datasheet do ADXL345 **está** no repo (`docs/terasic/ADXL345.pdf`,
  Rev. E) e foi conferido na revisão P7 (`docs/REVISAO_DATASHEET.md`). O que só
  a placa pode confirmar: a fiação física SDIO/SDO real, a orientação dos eixos
  do chip na montagem e o comportamento com ruído real — o resto fecha em
  simulação e timing.
