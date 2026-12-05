# Relatório completo de progresso — projeto ANGLE GAME (Verilog, DE10-Lite)

Repositório investigado em `/home/kaick/Área de trabalho/UFLA/2semestre/LabCircuitosDigitais/Trabalho_Final`, sem qualquer modificação (verificado `git status`/`git diff`; única entrada `?? backup/`, que já existia untracked). Ferramentas: **Icarus Verilog 13.0** (`iverilog`/`vvp`, em `/usr/bin`) e **Quartus Prime Lite 25.1std** instalado em `~/altera_lite/25.1std/quartus/bin/quartus_sh`, **não** presente no `PATH`. Simulação/compilação rodadas em diretórios temporários fora do repositório (`/tmp/opencode/...`); nada versionado foi alterado.

---

## 1. Inventário e estrutura

Listagem com `find` excluindo `.git`, `db/`, `incremental_db/`, `*.vcd`, `*.vvp` e artefatos (executado com `-prune`; `backup/` é uma cópia **untracked** incluída por não estar em `.gitignore`):

```
./
├── Angles-game-in-Verilog-for-DE10-Lite.qpf      (projeto Quartus)
├── Angles-game-in-Verilog-for-DE10-Lite.qsf      (settings/fontes/pinagem)
├── Angles-game-in-Verilog-for-DE10-Lite.qws      (workspace, ignorado)
├── .gitignore
├── docs/                 (vazio)
├── sim/                  (vazio)
├── project/              (vazio)
├── rtl/
│   ├── angles_game_top.v
│   ├── sync_debounce_edge.v
│   ├── clk_tick_gen.v
│   ├── lfsr_rng.v
│   ├── score_calc.v
│   ├── bin2bcd.v
│   ├── seg7_decoder.v
│   └── angles_game.sdc
├── tb/
│   ├── tb_angles_game_top.v
│   ├── tb_bin2bcd.v
│   ├── tb_lfsr_rng.v
│   └── tb_score_calc.v
└── backup/               (untracked; snapshot antigo QSF/QPF/RTL/TB, QSF quebrado)
```

### Arquivos HDL (módulo declarado; linhas = `wc -l`; sintetizável × testbench)

| Caminho | Linhas | Módulo(s) declarado(s) | Tipo |
|---|---:|---|---|
| `rtl/angles_game_top.v` | 186 | `angles_game_top` (linha 17) | Sintetizável (top) |
| `rtl/sync_debounce_edge.v` | 60 | `sync_debounce_edge` (linha 6) | Sintetizável |
| `rtl/clk_tick_gen.v` | 49 | `clk_tick_gen` (linha 5) | Sintetizável |
| `rtl/lfsr_rng.v` | 30 | `lfsr_rng` (linha 7) | Sintetizável |
| `rtl/score_calc.v` | 56 | `score_calc` (linha 10) | Sintetizável |
| `rtl/bin2bcd.v` | 33 | `bin2bcd` (linha 7) | Sintetizável |
| `rtl/seg7_decoder.v` | 57 | `seg7_decoder` (linha 18) | Sintetizável |
| `tb/tb_angles_game_top.v` | 129 | `tb_angles_game_top` | Testbench |
| `tb/tb_bin2bcd.v` | 76 | `tb_bin2bcd` | Testbench |
| `tb/tb_lfsr_rng.v` | 48 | `tb_lfsr_rng` | Testbench |
| `tb/tb_score_calc.v` | 66 | `tb_score_calc` | Testbench |

Cópia em `backup/`: `backup/rtl/*.v`, `backup/tb/*.v`, `backup/*.qpf/qsf`, `backup/rtl/angles_game.sdc`. Não há `timescale` nos arquivos RTL (só nos TBs `timescale 1ns/1ps`). Nenhum `initial` em RTL sintetizável; testbenches usam `initial`. Linguagem Verilog-2001 (compila com `iverilog -g2001`). `$clog2` (`sync_debounce_edge.v:20`) é extensão Verilog-2005/IEEE-1364-2005, aceita por Icarus/Quartus apesar do rótulo "Verilog-2001".

### Módulos da arquitetura esperada

| Módulo esperado | Status | Evidência |
|---|---|---|
| `top_angle_game.v` | **Existe com nome diferente** | top real = `angles_game_top` (`rtl/angles_game_top.v:17`; QSF `TOP_LEVEL_ENTITY angles_game_top`, linha 42; `rtl/angles_game.sdc` port `CLOCK_50`; commit `90d5b1f`) |
| `sync_debounce_edge.v` | **Existe** | `rtl/sync_debounce_edge.v:6`; QSF linha 56 |
| `clk_tick_gen.v` | **Existe** | `rtl/clk_tick_gen.v:5`; QSF linha 57 |
| `lfsr_rng.v` | **Existe** | `rtl/lfsr_rng.v:7`; QSF linha 58 |
| `adxl345_spi_master.v` | **Ausente** | nenhuma ocorrência `adxl|spi|miso|mosi|sclk|gsensor` no repo |
| `adxl345_ctrl.v` | **Ausente** | idem; sem inicialização BW_RATE/DATA_FORMAT/POWER_CTL nem leitura DATAX0 |
| `angle_calc.v` | **Ausente** | sem `atan2`/CORDIC/tabela; ângulo do jogador vem de chaves `SW[0]/SW[1]` (`angles_game_top.v:119-122`) |
| `score_calc.v` | **Existe** | `rtl/score_calc.v:10`; QSF linha 59 |
| `bin2bcd.v` | **Existe** | `rtl/bin2bcd.v:7`; QSF linha 60 |
| `seg7_decoder.v` | **Existe** | `rtl/seg7_decoder.v:18`; QSF linha 61 |
| `display_mux.v` | **Ausente** | sem mux; 6 decoders instanciados direto no top (`angles_game_top.v:174-179`) |
| `game_fsm.v` | **Existe com nome diferente / não modularizado** | FSM embutida no top `always @(posedge CLOCK_50)` (`angles_game_top.v:98-149`); não é módulo separado; 3 estados, não os 6 esperados |
| `.qsf` | **Existe** | `Angles-game-in-Verilog-for-DE10-Lite.qsf` (nome difere do `.qpf`, ok) |
| `.qpf` | **Existe** | `Angles-game-in-Verilog-for-DE10-Lite.qpf` |
| `.sdc` | **Existe** | `rtl/angles_game.sdc`; nome `angles_game.sdc`, não `top_angle_game.sdc` |
| testbenches `*_tb.v` | **Existem com nome diferente** | padrão atual é `tb_*.v` (`tb_angles_game_top.v`, `tb_score_calc.v`, `tb_bin2bcd.v`, `tb_lfsr_rng.v`); `*_tb.v` não casaria |

### Verificação da observação conhecida (nome do top)

- **Internamente consistente:** nome do módulo `angles_game_top` (`angles_game_top.v:17`) == `TOP_LEVEL_ENTITY angles_game_top` (QSF linha 42) == arquivo `rtl/angles_game_top.v` (QSF linha 55) == testbench `angles_game_top dut` (`tb_angles_game_top.v:16`) == `fit.summary` "Top-level Entity Name : angles_game_top". Commit `90d5b1f` corrigiu exatamente isso ("top=angles_game_top").
- **Diverge da especificação:** spec pede `top_angle_game`; repo usa `angles_game_top`.
- **Snapshot quebrado em `backup/`:** `backup/...qsf` (untracked) tem `TOP_LEVEL_ENTITY "Angles-game-in-Verilog-for-DE10-Lite"` (nome do projeto, não do módulo) e **não lista nenhum `VERILOG_FILE`/`SDC_FILE`**; `backup/...tb_score_calc.v` tem sintaxe quebrada `integer diffs: integer errors = 0;`. Não é a versão rastreada; o que vale é o `.qsf` da raiz.
- **Nome do pino de clock** também diverge: spec `MAX10_CLK1_50`; repo `CLOCK_50` (`angles_game_top.v:18`; `angles_game.sdc:4`).

---

## 2. Histórico git

`git log --stat --oneline` (branch `master`; `git branch -a` → só `* master`, **nenhum remoto** `git remote -v` vazio; HEAD = `90d5b1f`). 4 commits:

| Commit | Título | O que alterou |
|---|---|---|
| `94e2d38` | Initial commit: ANGLE GAME Verilog project for DE10-Lite | Cria tudo: `.qpf`, `.qsf`, `rtl/angles_game.sdc`, 7 RTL, 4 TBs, `.gitignore`. QSF inicial com `TOP_LEVEL_ENTITY "Angles-game-in-Verilog-for-DE10-Lite"` e **sem** lista de fontes/SDC; `.gitignore` 19 linhas. `tb_score_calc.v` com sintaxe inválida (`integer diffs: integer errors = 0;`). `.sdc` inicial 14 linhas. |
| `85e2285` | Fix tb_score_calc syntax; ignore *.vcd | `tb/tb_score_calc.v` (remove `integer diffs`, 2 linhas); `.gitignore` +`*.vcd`. |
| `bfddba8` | Fix debounce logic in sync_debounce_edge; self-checking tb_angles_game_top | `sync_debounce_edge.v` (+17/-…: contador só incrementa quando `sync_reg[1]!=stable_reg`, satura em `DEBOUNCE_COUNT`, reset robusto com `async_in`, zera contador); `tb_angles_game_top.v` 82→129 (auto-verificável `check`, `key0_press`, `sw0_pulse`, `sw1_pulse`, `HOLD_NS/SETTLE_NS=30ms`, `check(...)`, `errors`, `$dumpfile`, `$dumpvars`). |
| `90d5b1f` | Fix Quartus project: add sources, top=angles_game_top, valid minimal SDC | `.qsf` (+12/-…: `TOP_LEVEL_ENTITY angles_game_top`, 7 `VERILOG_FILE`, `SDC_FILE`, `PROJECT_OUTPUT_DIRECTORY output_files`, `EDA_*`, `BOARD`, `ORIGINAL_QUARTUS_VERSION`, `DEVICE 10M50DAF484C6GES`); `angles_game.sdc` (→8 linhas: só `create_clock` + `derive_clock_uncertainty`, remove `set_input_delay/set_output_delay`, msg "valid minimal SDC"). |

### Artefatos que deveriam estar no `.gitignore`

- **Nenhum arquivo rastreado é artefato** (`git ls-files` lista só HDL + `.qpf/.qsf` + `.sdc` + `.gitignore`). `db/`, `incremental_db/`, `output_files/`, `*.vcd`, `*.sof`, `*.qws`, `*.pin`, `*.rpt`, `*.summary`, `*.jdi`, `*.done`, `*.pof`, `*.smsg`, `*.bak`, `*.hex`, `*.log`, `*.tmp`, `*.qar`, `*.sopcinfo`, `simulation/` **já estão cobertos** por `.gitignore` (linhas 1–20).
- No disco existem `db/`, `incremental_db/`, `Angles-game-in-Verilog-for-DE10-Lite.qws` (ignorados) — não versionados. `output_files/` só gerado na cópia temporária.
- **`backup/`** está untracked mas **não** no `.gitignore` → vai ser commitado acidentalmente; contém um `.qsf` quebrado. Recomenda-se ignorar `backup/`.
- **`*.vvp`** não está no `.gitignore` (só `*.vcd`).

---

## 3. Análise estática do código

Ferramenta: `iverilog -g2001 -Wall` + compilação Quartus 25.1std + inspeção. **Nenhum `initial` em RTL sintetizável** (grep `initial rtl/*.v` vazio). **Clock único** `CLOCK_50`/`clk` 50 MHz em todos os `always @(posedge ...)`; sem clocks gerados/PLL/múltiplos domínios; sem CDC formal. **Reset** síncrono ativo-alto interno `rst`; fonte **não sincronizada/debounced**.

### `angles_game_top` (`rtl/angles_game_top.v`, 186 linhas)

- Portas (linhas 17-23): `CLOCK_50`, `KEY[1:0]`, `SW[9:0]`, `HEX0..HEX5 [7:0]`, `LEDR[9:0]`. **Divergências vs spec:** `CLOCK_50` ≠ `MAX10_CLK1_50`; `KEY[1]`=reset ≠ spec `KEY[1]`=gerar alvo; `KEY[0]`=start+confirmar ≠ spec só confirmar; `SW[0]`=incrementa ângulo (`SW[1]`=decrementa) ≠ spec `SW[0]`=inicia/reinicia; sem `SW[9]` calibração; sem entradas `GSENSOR_*`. Saídas não conectadas no QSF. Nome `angles_game_top` ≠ `top_angle_game`.
- **Reset**: `wire rst = ~KEY[1];` (linha 26) ativo-alto síncrono amostrado em `posedge` (linhas 98-106) — **`KEY[1]` não passa por sincronizador/debounce**; em tese reset em qualquer estado, mas fonte assíncrona. **Não** é `SW[0]` (spec §7).
- **Borda de tecla**: `KEY[0]` alimenta `sync_debounce_edge`, usa `rising_edge` `key0_rise` (linhas 39-47). Em hardware DE10-Lite `KEY` é **ativo-baixo**: `rising_edge` dispara ao **soltar**, não ao **pressionar**. `falling_edge`/`sync_out` não usados. O TB (`tb_angles_game_top.v:51-59`, comentário linha 51; `:83-88`) reproduz "borda de subida (soltar) dispara". **Conflita com spec "pressiona KEY[0]: confirma".**
- **FSM** (linhas 78-149): `localparam S_IDLE=0,S_PLAY=1,S_RESULT=2`; `reg[1:0] state`; `default→S_IDLE`. Estados: `S_IDLE→S_PLAY` (key0_rise, linhas 112-115); `S_PLAY→S_RESULT` (key0_rise, 135-138); `S_RESULT→S_IDLE` (key0_rise, 141-144); self-loops implícitos. **Todos alcançáveis, nenhum estado sem saída, `default` cobre `2'b11`.** Mas **não** são `IDLE/WAIT_GEN/SHOW_TARGET/PLAYING/ROUND_RESULT/FINAL`; **não há `WAIT_GEN`, `SHOW_TARGET`(3 s), `FINAL`, nem timeout automático de `PLAYING`(10 s)** (em `S_PLAY`, espera `key0_rise` indefinidamente; `time_used` satura em 10, linhas 124-133). `tick_1s`/`tick_1ms` gerados e **não usados** (linhas 29-36); só `tick_10ms`. **Sem contagem de 3 rodadas nem acumulador.**
- `localparam` de tempo/peso: só estados da FSM (78-80). `time_used [3:0]`, `timer_cnt[6:0]`, `player_angle[7:0]`, `target_angle[7:0]`, `score[15:0]` (82-87); `4'd10`, `7'd99`, `8'd180`, `8'd90` literais. **Sem `localparam` para `SHOW_TARGET=3s`, `PLAYING=10s`, `N_ROUNDS=3`, `SCORE_MAX=1000`, `CLK_FREQ`.**
- `player_angle` inicializado em 90 (`S_IDLE`, linha 109), faixa 0..180 (119-122). Não vem do acelerômetro.
- **Binário→BCD→7-seg** (151-179): `bin2bcd #(.WIDTH(8),.DIGITS(3))` alvo; `bin2bcd #(.WIDTH(16),.DIGITS(3))` score; 6×`seg7_decoder`. **`score` é exibido em 3 dígitos: pontuação 1000 → "000"** (`DIGITS=3`, linhas 159-162; `bin2bcd` trunca; header linha 12 admite "score 1000 aparece como 000"; `angles_game_top.v:153` diz "0..999"). Conflita com "resultado de 0 a 1000". bin2bcd header linha 4 sugere `WIDTH=11,DIGITS=4`. `LEDR[1:0]=state`, `LEDR[2]=S_PLAY`, `LEDR[3]=S_RESULT`, `LEDR[9:4]=0` (182-185) → `LEDR[9:4]` presos em GND.
- **Sem display_mux** e **sem modo de calibração `SW[9]`.**

### `score_calc` (`rtl/score_calc.v`, 56 linhas)

- Portas: `target[7:0], player[7:0], time_used[3:0]`, saída `score[15:0]`; `parameter E_MAX=45`, `ACCEPT_SUPPLEMENT=1` (11-12). Ligação no top com larguras corretas (`angles_game_top.v:90-96`). Comb `always @(*)` (24). **`parameter`, não `localparam`.**
- Fórmula (24-53): `err=min(|θ-T|,|θ-(180-T)|)` (`ACCEPT_SUPPLEMENT`, 28-34); `err>=E_MAX→0` (36-38); `P=((E_MAX-err)/E_MAX)^2` em **ponto fixo Q16** `p_fp=(pe*pe*65536)/(E_MAX*E_MAX)` (39-40); tempo `tf_fp=1; if time_used<=1 / (10-t)*65536/9 (2..9) / 0 if >=10` (42-47); peso `w_fp=(85*65536+15*tf_fp)/100` (49); `score64=(64'd1000*p_fp*w_fp)>>32` (51); `score=score64[15:0]` (52). Comentário linhas 5-6 confirma `Tf=1-max(0,t-1)/9`, `Score=1000*P*(0.85+0.15*Tf)`. **Pesos 85/15, `E_MAX=45`, `1000`, `Q16=65536`, `9`, `10`, `180` não são `localparam` nomeados.**
- **Divisão**: `/` por **constantes** (`E_MAX*E_MAX`, `/9`, `/100`) + `%181` (`lfsr_rng`) → **não** divisor runtime, mas **síntese gera lógica combinacional enorme**; **não é divisão genérica** mas também não é pipeline. Combinacional `score_calc` direto no `D` de `score` (`angles_game_top.v:90-96,135-137`). **`integer` 32-bit**; `score64[63:0]`. `score` truncado `[15:0]`.
- **Atribuições incompletas → LATCHES inferidas**: `diff2` só no ramo `ACCEPT_SUPPLEMENT!=0` (29); `pe`,`p_fp`,`tf_fp`,`w_fp`,`score64` só no ramo `else` de `err>=E_MAX` (36-53), não atribuídas quando `err>=E_MAX`. **Confirmado por Quartus `Warning (10240) inferring latch(es) ... score_calc.v(25): pe, p_fp, tf_fp, w_fp, score64`.** Saída `score` **não** latchada (atribuída em todos os caminhos). Internos mortos na saída, mas violam regra.
- **Bloqueante×não-bloqueante**: comb `always @(*)` usa `=` (correto); sem mistura neste bloco; resto do projeto sequencial `<=`, combinacional `=`. **Sem mistura.**
- Sem `initial`.
- Resultados verificados por simulação (Icarus + `tb_score_calc` + testes ad-hoc): perfeito→1000; `t=1→1000`,`t=2→983`,`t=9→866`,`t=10→849` (truncamento Q16: `w=55705` vs `0.85*65536=55705.6` → 849, não 850); `err=E_MAX→0`; suplemento `T=0/P=180→1000`, `T=180/P=0→1000`, `T=30/P=150→1000`; `err=44→0` (teórico 0.42→0).

### `clk_tick_gen` (`rtl/clk_tick_gen.v`, 49)

- `clk`,`rst`, saídas `tick_1ms`,`tick_10ms`,`tick_1s`. `cnt_1ms[25:0]`→49999 (1 ms a 50 MHz), `cnt_10ms[6:0]`→9, `cnt_1s[9:0]`→999; `assign` (45-47). `rst` síncrono. **Magic numbers; sem `localparam` para `CLK_FREQ=50_000_000`, `50_000`, etc.** `rst` não re-sincronizado. `tick_1ms`/`tick_1s` não consumidos pelo top. Sem latch/initial.

### `lfsr_rng` (`rtl/lfsr_rng.v`, 30)

- `clk`,`rst`,`angle[7:0]`; `parameter [15:0] SEED=16'hACE1`. 16-bit Fibonacci LFSR `lfsr<={lfsr[14:0], lfsr[15]^lfsr[13]^lfsr[12]^lfsr[10]}` (22; polinômio x^16+x^14+x^13+x^11+1, linha 17). `rst→SEED`. `angle = lfsr % 181;` (26-28) comb. **Período medido = 65535 (2^16-1, maximal-length)** (simulação).
- **Sorteio sem rejeição**: `lfsr%181` tem viés residual (`65536=362*181+74`; header linha 4 "vies desprezivel"); **spec exige "Sorteio com rejeição para 0–180"**. Faixa 0..180 ✓ (`tb_lfsr_rng` + teste). **`%181` trunca 32→8 bits: `Warning (10230) truncated value with size 32 to match size of target (8)` lfsr_rng.v:27** (inofensivo pois resultado<181). Sem enable; LFSR corre livre; amostragem no `key0_rise`. Sem `initial`.
- **Amostragem no top é `key0_rise` (KEY[0])**, não `KEY[1]` (spec).

### `sync_debounce_edge` (`rtl/sync_debounce_edge.v`, 60)

- `async_in`,`clk`,`rst`,`sync_out`,`rising_edge`,`falling_edge`; `parameter DEBOUNCE_MS=20`, `CLK_FREQ_HZ=50_000_000`. **`localparam DEBOUNCE_COUNT=(CLK_FREQ_HZ/1000)*DEBOUNCE_MS=1000`, `CNT_WIDTH=$clog2(DEBOUNCE_COUNT+1)=10`.** 2 FFs `sync_reg`, `stable_reg`, `stable_prev`. `rst` síncrono; reset precarrega `sync_reg<={2{async_in}}`, `stable_reg/stable_prev<=async_in` (28-54). Debounce conta até 1000 ciclos (~20 ms) só enquanto `sync_reg[1]!=stable_reg`, satura, zera; edges 1 ciclo (`stable_reg & ~stable_prev` / `~stable_reg & stable_prev`, 56-58). **Sem latch, sem `initial`, sem mistura.** `sync_out`,`falling_edge` não usados no top.
- **Não é aplicado a todas as entradas**: `KEY[1]`(reset) não; `SW[0]`,`SW[1]` sim; `SW[2..9]` não (não usados); sem entradas de acelerômetro.

### `bin2bcd` (`rtl/bin2bcd.v`, 33)

- `bin[WIDTH-1:0]`,`bcd[4*DIGITS-1:0]`; `parameter WIDTH=8,DIGITS=3`. Double-dabble comb (19-31); `tmp[4*j +: 4]` (indexed part-select V2001); `tmp`/`bcd` sempre atribuídos. **Sem latch.** `WIDTH=16,DIGITS=3` → **1000→`000`** (verificado); `tb` usa `WIDTH=16,DIGITS=4` separado. Sem `initial`.

### `seg7_decoder` (`rtl/seg7_decoder.v`, 57)

- `char_code[4:0]`,`dp_on`,`seg[7:0]`. **Ativo-baixo** (`seg[6:0]=~pat`, `seg[7]=dp_on?0:1`, 52-55). `case` 0..9,10'A',11'P',12'L',13'Y',14'r',15'S',16'c',17'-',18'branco',19'E',`default`, sempre `pat` (26-50). Comb, sem latch/initial. `dp_on` tied `1'b0` no top. `seg[7]`(dp) preso em VCC (não usado). **Sem testbench.**

---

## 4. Pinagem e constraints

### `.qsf` (`Angles-game-in-Verilog-for-DE10-Lite.qsf`, 62 linhas)

- `FAMILY "MAX 10"` (40); `DEVICE 10M50DAF484C6GES` (41); `TOP_LEVEL_ENTITY angles_game_top` (42) ✓ **== módulo real**; `BOARD "MAX 10 DE10 - Lite"` (47); `PROJECT_OUTPUT_DIRECTORY output_files` (46); `EDA_SIMULATION_TOOL "Questa Altera FPGA (Verilog)"`, `EDA_TIME_SCALE 1ps`, `EDA_OUTPUT_DATA_FORMAT VERILOG HDL`, `EDA_GENERATE_FUNCTIONAL_NETLIST OFF` (48-54); fontes `VERILOG_FILE rtl/{angles_game_top,sync_debounce_edge,clk_tick_gen,lfsr_rng,score_calc,bin2bcd,seg7_decoder}.v` (55-61); `SDC_FILE rtl/angles_game.sdc` (62). **`grep -c set_location_assignment = 0`.**
- **DEVICE mismatch:** spec/referência **10M50DAF484C7G** (DE10-Lite real); projeto **10M50DAF484C6GES** (também no `.sdc` comentário). Compila (Quartus usa *preliminary* timing para C6GES) mas pode diferir do silício. **Não confirmável a partir do repo; manual oficial ausente.**
- **Clock:** porta top `CLOCK_50`, **não** `MAX10_CLK1_50`; **nenhum `set_location_assignment`**; **pino P11 não confirmável a partir do repo**; `docs/` vazio; `angles_game.sdc` referencia URL externa `https://www.altera.com/literature/ug/qts-DE10-Lite.html` (não disponível localmente).

### Pinos esperados vs projeto

| Sinal esperado | Esperado DE10-Lite | No projeto |
|---|---|---|
| `MAX10_CLK1_50` | pino P11, 50 MHz | porta `CLOCK_50`; **sem atribuição de pino**; `create_clock ... [get_ports CLOCK_50]`; **não confirmado no repo** |
| `KEY[1:0]` | KEY0/KEY1 ativos baixos | porta `KEY[1:0]`, ativo-baixo; `KEY[0]` confirmar; `KEY[1]`=reset (**spec: `KEY[1]`=gerar alvo**); **sem pino atribuído** |
| `SW[9:0]` | SW0..SW9 | porta `SW[9:0]`; só `SW[0]`,`SW[1]` usadas (**spec: `SW[0]`=start/restart**); `SW[9]` calibração ausente; **sem pino atribuído** |
| `HEX0..HEX5` | 7-seg ativo baixo + dp | `[7:0]`, ativo-baixo; **sem pino atribuído** |
| `LEDR[9:0]` | LEDs ativos altos | `LEDR[9:0]`, `LEDR[9:4]=0`; **sem pino atribuído** |
| `GSENSOR_*` (ADXL345: `GSENSOR_SCLK`,`GSENSOR_SDI`,`GSENSOR_SDO`,`GSENSOR_CS_N`,`GSENSOR_INT1/2`) | acelerômetro onboard | **nada; sem módulo nem pinos** |

Quartus reporta **`Critical Warning (169085): No exact pin location assignment(s) for 71 pins of 71 total pins`** + `Warning (15714) incomplete I/O assignments`. 71 pinos: 1 clk + 2 KEY + 10 SW + 48 HEX + 10 LEDR. 8 pinos sem lógica (`SW[2]..SW[9]`, `Warning (15610)`), saídas presas (`Warning (13410)`). **Manual oficial da DE10-Lite não está no repositório; pinos não inventados.** `set_location_assignment`, `set_input_delay`, `set_output_delay`, `set_false_path`, `set_multicycle_path`, `set_max_delay`, `set_clock_groups` ausentes.

### `.sdc` (`rtl/angles_game.sdc`, 8 linhas)

- `create_clock -name {CLOCK_50} -period 20.000 [get_ports CLOCK_50]` (4): **20 ns = 50 MHz** ✓, aplicado a `CLOCK_50`. `derive_clock_uncertainty` (6). **Arquivo mínimo**; falta todo I/O timing; comentário linha 8. Porta `CLOCK_50` existe (≠ nome `MAX10_CLK1_50` da spec).
- `.qpf` (31 linhas): `QUARTUS_VERSION 25.1`, `DATE`, `PROJECT_REVISION`, sem fontes.

---

## 5. Testbenches

Nomes `tb_*.v` (não `*_tb.v`); **`timescale 1ns/1ps`**; Icarus não acha erros de sintaxe (só aviso de `timescale` nos RTL). **4 testbenches**, `sim/` vazio.

| Testbench | Linhas | Cobre | Auto-verificável? |
|---|---:|---|---|
| `tb/tb_angles_game_top.v` | 129 | Top; reset→IDLE; `player_angle=90`; IDLE→PLAY (`target 0..180`); `SW0` inc/`SW1` dec; PLAY→RESULT; `score 0..1000`; `score==score_calc_w`; RESULT→IDLE; debounce 20 ms (HOLD/SETTLE 30 ms); `$dumpfile` | **Sim** (`check`, `errors`, `OK/FALHA`, `TODOS OS TESTES PASSARAM`); **espelha comportamento atual (3-estado, KEY[1]=reset, soltar dispara), não a spec** |
| `tb/tb_score_calc.v` | 66 | `score_calc E_MAX=45,ACCEPT_SUPPLEMENT=1`; perfeito rápido≈1000; `t=10→850±10`; `err>=E_MAX→0`; `err=22→[200,350]`; suplemento `T=30/P=150`; `T=0`; `T=180` | **Sim** (faixas `lo..hi`, `FALHA`, `errors`) |
| `tb/tb_bin2bcd.v` | 76 | `bin2bcd` 3-díg `WIDTH=8`; 4-díg `WIDTH=16`; 0,5,10,99,100,180,255; 0,99,999,1000,9999 | **Sim** (`check3` imprime `FALHA`; `check4` conta silencioso; `errors`) |
| `tb/tb_lfsr_rng.v` | 48 | `lfsr_rng`; faixa 0..180 por 100000 ciclos; variação | **Sim** (faixa; **não** testa rejeição/uniformidade/período) |

### Cobertura exigida vs presente

| Testbench exigido | Status | Evidência |
|---|---|---|
| `game_fsm` | **FALTA** | FSM no top; `tb_angles_game_top` testa transições mas módulo separado inexistente |
| `score_calc` | **OK** | `tb_score_calc.v` |
| `angle_calc` | **FALTA** | módulo inexistente |
| `lfsr_rng` | **OK** (parcial) | `tb_lfsr_rng.v`; sem teste de rejeição/uniformidade |
| `adxl345_spi_master` / `adxl345_ctrl` | **FALTA** | módulos inexistentes |
| `bin2bcd` | **OK** | `tb_bin2bcd.v` |
| `seg7_decoder` | **FALTA** | módulo existe, sem testbench |
| `sync_debounce_edge` | **FALTA** | módulo existe (fix `bfddba8`), sem testbench próprio; só indireto via top |
| `clk_tick_gen` | **FALTA** | sem testbench |
| `top` (`angles_game_top`) | **OK** | `tb_angles_game_top.v` |

### Script de simulação

**Ausente.** Nenhum `.do`, `Makefile`, `*.mk`, `*.sh`, `*.f`, `sim/`/`project/` vazios; `.qsf` aponta Questa (`EDA_SIMULATION_TOOL`, linha 48) mas **Questa/ModelSim não instalado**. **Icarus 13.0 disponível.**

### Execução (Icarus Verilog 13.0, `-g2001`, diretório temporário `/tmp`, fora do repo)

Rodados `iverilog -g2001 -Wall -s <tb> rtl/*.v tb/<tb>.v && vvp`. VCD do `tb_angles_game_top` emitido em `/tmp` (não no repo); aviso `Some modules have no timescale`.

| Testbench | Resultado observado | Veredito |
|---|---|---|
| `tb_angles_game_top` | `OK x12`, `=== TODOS OS TESTES PASSARAM ===` | **PASS** |
| `tb_score_calc` | `OK x7`, `=== TODOS OS TESTES PASSARAM ===`; ex. perfeito→1000, `t=10→849`, suplemento→1000 | **PASS** |
| `tb_bin2bcd` | `=== TODOS OS TESTES PASSARAM ===` | **PASS** |
| `tb_lfsr_rng` | `=== TODOS OS TESTES PASSARAM (faixa 0..180 OK) ===` | **PASS** |

Testes ad-hoc (temp, fora repo): `lfsr` período **65535**; `bin2bcd 1000→000`; `err=44→0`; `err=45→0`; `score t=1→1000,t=2→983,t=9→866,t=10→849`. **Nada restou modificado no repositório.**

---

## 6. Compilação (Quartus)

- **`quartus_sh` não está no `PATH`.** Quartus Prime **Lite 25.1std.0 Build 1129** encontrado em `~/altera_lite/25.1std/quartus/bin/quartus_sh`. **Não** é "não disponível"; segue lista manual.
- Executado em **cópia temporária** `/tmp/opencode/quartus` (`.qpf/.qsf` + `rtl/`, excluindo `.git/db/output_files`), `quartus_sh --flow compile Angles-game-in-Verilog-for-DE10-Lite`. **exit=0; "0 errors, 47 warnings".** `db/`, `output_files/` criados **só na cópia**; repo intacto.
- **Erros:** 0.
- **Warnings críticos / relevantes:**
  - `Critical Warning (169085): No exact pin location assignment(s) for 71 pins of 71 total pins` + `(15714)`.
  - `Critical Warning (332148): Timing requirements not met` (3×: Slow 1200mV 85C, Slow 1200mV 0C, Fast 1200mV 0C).
  - `Warning (334000): Timing characteristics of device 10M50DAF484C6GES are preliminary`.
  - `Warning (10240) inferring latch(es)... score_calc.v(25): pe`, `p_fp`, `tf_fp`, `w_fp`, `score64`. **Latches inferidas.**
  - `Warning (10230) truncated value with size 32 to match size of target (8) lfsr_rng.v(27)`.
  - `Warning (15610) No output dependent on input pin "SW[2..9]"`, `Warning (21074) 8 input pins do not drive logic`, `Warning (13410) ... stuck at VCC/GND`, `Warning (13024)`, `(14320)/(14284)/(14285) synthesized away`, `(18236) NUM_PARALLEL_PROCESSORS`, `(292013) LogicLock license`, `Can't run Report Timing Closure Recommendations... family not supported`.
- **Recursos** (`fit.summary`, `angles_game_top`, MAX 10 10M50DAF484C6GES): **LEs 2.600/49.760 (5%)**; comb 2.596; **registradores 167/49.760 (<1%)**; **pinos 71/360 (20%)**; mem 0; **multiplicadores 16/288 (6%)**; PLL 0.
- **Timing/slack** (`sta.summary`, `CLOCK_50`, período 20 ns):
  - Setup **Slow 1200mV 85C**: slack **-108.054**, TNS -1770.858
  - Setup **Slow 1200mV 0C**: slack -96.288, TNS -1564.319
  - Setup **Fast 1200mV 0C**: slack -41.418, TNS -659.159
  - Hold: +0.325 / +0.295 / +0.148 (ok); pulse-width +9.6 / +9.7 / +9.4
  - **Fmax = 8.6 MHz (`CLOCK_50`)** vs **50 MHz exigido → falha de timing**. Pior caminho **`time_used[0] → score[14]`** (e `player_angle`/`target_angle → score[*]`) pela lógica combinacional de `score_calc` (multiplicadores + `/const` + 64-bit + `>>32`) sem pipelining.
- **Sem Quartus no PATH:** alternativa manual = `~/altera_lite/25.1std/quartus/bin/quartus_sh`. O que precisaria ser verificado manualmente (não observável aqui): **pin assignments reais da DE10-Lite**, **`DEVICE 10M50DAF484C7G` vs C6GES**, `set_input_delay/set_output_delay`, **reset/CDC da `KEY[1]`**, **fechamento de timing a 50 MHz**, remover latches, `*.sof` real; teste em hardware.

---

## 7. Aderência à especificação

| Requisito | Status | Evidência (arquivo:linha / commit) |
|---|---|---|
| **ADXL345**: inicialização `BW_RATE`,`DATA_FORMAT`,`POWER_CTL` e leitura em rajada `DATAX0` (SPI) | **FALTA** | nenhuma `adxl345_*`, nenhum `GSENSOR_*`, nenhum SPI; ângulo do jogador por `SW[0]/SW[1]` (`angles_game_top.v:119-122`); `grep adxl|spi|...` vazio; QSF sem pinos |
| **Ángulo via atan2 (CORDIC ou tabela), dobra 0–180, limiar de magnitude** | **FALTA** | sem `angle_calc`, `atan2`, CORDIC, fold, `MAG_MIN`; `player_angle` manual 0..180; único "limiar" é `err>=E_MAX` de pontuação (`score_calc.v:36`) |
| **Sorteio com rejeição para 0–180** | **PARCIAL** | `lfsr_rng.v:22,27` `lfsr%181`, faixa 0..180, período 65535; **módulo-181, não rejeição**; viés residual (`lfsr_rng.v:4`); aviso `10230`; spec exige rejeição |
| **FSM: IDLE, WAIT_GEN, SHOW_TARGET(3 s), PLAYING(10 s), ROUND_RESULT, FINAL** | **PARCIAL/FALTA** | hoje `S_IDLE→S_PLAY→S_RESULT` (`angles_game_top.v:78-80,98-149`); **sem `game_fsm` separado, sem `WAIT_GEN`, sem `SHOW_TARGET` 3 s, sem auto-timeout `PLAYING` 10 s, sem `ROUND_RESULT`, sem `FINAL`, sem 3 rodadas**; infra `clk_tick_gen` (`tick_1s` não usado) |
| **Reset por `SW[0]` em qualquer estado** | **FALTA** | reset `rst=~KEY[1]` (`angles_game_top.v:26`), aplicado em qualquer estado (98-106); **`SW[0]` = incrementa** (119-120); `KEY[1]`=reset ≠ `KEY[1]`=gerar alvo da spec |
| **Aceitação de T e 180 − T** | **OK** | `score_calc.v:3,28-34` `ACCEPT_SUPPLEMENT=1`, `err=min(|θ-T|,|θ-(180-T)|)`; verificado `T=0/P=180→1000`,`T=180/P=0→1000`,`T=30/P=150→1000`; `tb_score_calc.v:53` |
| **Fórmula pontuação: P quadrático, `E_MAX=45`, peso tempo 15%, média de 3 rodadas (0..1000)** | **PARCIAL** | por rodada OK: `P=((E_MAX-err)/E_MAX)^2` Q16 (`score_calc.v:39-40`); `E_MAX=45` (`:11`); `0.85+0.15*Tf`, `Tf=1-max(0,t-1)/9`, `time_used 0..10` (`:42-49`); `1000*P*w` (`:51`); per-round 0..1000; **mas sem `localparam`, sem 3 rodadas, sem média, sem acumulador; `score=1000→"000"` (3 díg); truncamento Q16 (`t=10→849`); latches internas**. Per-round não é o total de partida |
| **Layout dos displays + modo de calibração `SW[9]`** | **PARCIAL/FALTA** | layout `HEX0-2`=score,`HEX3-5`=alvo,`LEDR`=estado (`angles_game_top.v:11-14,151-185`); **sem `display_mux`, sem calibração, `SW[9]` não usado** (`SW[9]` "no output dependent"); score 1000→000; dp não usado |
| **Debounce e sincronização de todas as entradas** | **PARCIAL** | `sync_debounce_edge` 2-FF+20 ms+borda (`sync_debounce_edge.v`); aplicado a `KEY[0]`,`SW[0]`,`SW[1]` (`angles_game_top.v:39-67`); **`KEY[1]`(reset) não sincronizado; `SW[2..9]` não usados; sem entradas de sensor; `rst` não sincronizado**. Nota: dispara em **soltar** (ativo-baixo→`rising_edge`), não em pressionar |

Outros achados de spec: `KEY[1]` gera alvo → **não** (`KEY[0]` inicia + `KEY[0]` confirma; `KEY[1]`=reset); `SW[0]` inicia/reinicia → **não** (`SW[0]`=inc); `KEY[0]` confirma → sim (mas soltar); `SW[0]` reset any-state → **não**; `SHOW_TARGET` 3 s / `PLAYING` 10 s → **não**; 3 rodadas → **não**; `top_angle_game` → **não** (`angles_game_top`); `MAX10_CLK1_50` → **não** (`CLOCK_50`); pino P11/C7G/pin assignments → **não verificável**; `*.qsf/.qpf/.sdc` + testbenches `*_tb.v` → **`.qsf/.qpf/.sdc` sim; `*_tb` não** (`tb_*`); `localparam` tempo/pesos → **PARCIAL**.

---

## 8. Riscos e bloqueios (5 maiores, prioridade)

1. **Bloqueante — nenhuma fonte de ângulo do jogador / ADXL345.** Não há `adxl345_spi_master`, `adxl345_ctrl`, `angle_calc`, `GSENSOR_*`, pinos nem inicialização (`BW_RATE/DATA_FORMAT/POWER_CTL`, `DATAX0`, `atan2`/CORDIC/fold/limiar). **O requisito central (inclinação pela placa) não existe; `player_angle` vem de switches.** Sem isto, nem compilação em hardware real é válida e nem **validação do sensor** é possível.
2. **Bloqueante — pinagem não atribuída + device errado.** `set_location_assignment=0`; 71/71 pinos sem local; `Critical Warning 169085`; `CLOCK_50` ≠ `MAX10_CLK1_50`/P11; `10M50DAF484C6GES` ≠ `10M50DAF484C7G`; **manual oficial ausente no repo**; `GSENSOR_*` sem pinos. **Na placa real não funciona.**
3. **Bloqueante — falha de timing a 50 MHz.** `Critical Warning 332148`, **Fmax 8.6 MHz**, setup slack −108.054 ns (`time_used[0]→score[14]`); `score_calc` combinacional gigante (mult + `/const` + `%181` + 64-bit) direto no registrador; `derive_clock_uncertainty` sem I/O timing; **modelos *preliminary***. **Mesmo compilando, não roda a 50 MHz.**
4. **FSM da partida incompleta.** Só `S_IDLE/S_PLAY/S_RESULT`; sem `game_fsm`, `WAIT_GEN`, `SHOW_TARGET`3s, `PLAYING`10s auto, `ROUND_RESULT`, `FINAL`, **3 rodadas + média**, acumulador; `tick_1s`/`tick_1ms` não usados. Não cumpre fluxo/resultado 0..1000.
5. **RTL higiene: latches + semântica + CDC + nomes + artefatos.** `inferring latch` em `score_calc` (`pe,p_fp,tf_fp,w_fp,score64`, `diff2`); `truncated 32→8` `lfsr%181`; reset `KEY[1]` não sincronizado; disparo em **soltar** vs "pressiona"; `score=1000→000`; `bin2bcd DIGITS=3`; `parameter` vs `localparam`; **top `angles_game_top` ≠ `top_angle_game`**; `tb_*` vs `*_tb`; sem script de simulação; `backup/` untracked quebrado + `*.vvp` fora do `.gitignore`.

---

## 9. Próximos passos recomendados (não executados)

Ordem sugerida; "módulo/agente" = quem executa:

1. **`angles_game_top`/`game_fsm` (agente de RTL):** **renomear** top p/ `top_angle_game` (arquivo+módulo+QSF+SDC+TB); **extrair `game_fsm.v`** com `IDLE→WAIT_GEN→SHOW_TARGET(3s)→PLAYING(10s)→ROUND_RESULT→FINAL`; `KEY[1]`=WAIT_GEN/gerar alvo; **`SW[0]`=start/restart reset em qualquer estado**; **contador de 3 rodadas + acumulador + média → total 0..1000**; auto-timeouts via `tick_1s`.
2. **`adxl345_spi_master.v` + `adxl345_ctrl.v` + `angle_calc.v` (agente de sensor/RTL):** driver SPI **mode 3**; init `BW_RATE`,`DATA_FORMAT`,`POWER_CTL`; **rajada `DATAX0..DATAZ1`**; `atan2`→**CORDIC** (ou tabela); **dobra 0–180**; **limiar de magnitude**; saída `player_angle`.
3. **`score_calc` (agente de RTL):** **remover latches** (inicializar `pe/p_fp/tf_fp/w_fp/score64/diff2`); **`localparam`** pesos/E_MAX/1000/Q16/9/10/180; **pipelining registrado**; `WIDTH=11,DIGITS=4` + mostrar **1000**; corrigir truncamento; **rejeição** em `lfsr_rng`.
4. **Pinagem/constraints (agente de Quartus):** **`set_location_assignment`** p/ `MAX10_CLK1_50`→P11 + `KEY`,`SW`,`HEX*`,`LEDR`,`GSENSOR_*` (**obter manual DE10-Lite**; confirmar **C7G**); `set_input_delay/set_output_delay`, `set_false_path` p/ reset/CDC, `set_clock_groups`; **sincronizar `KEY`/`SW`/`SW[0]` reset** (2-FF); `CLOCK_50`→`MAX10_CLK1_50`.
5. **Fechar timing (agente de Quartus):** re-rodar `quartus_sh --flow compile`, exigir **setup slack ≥0 a 50 MHz**, verificar `Warning 10240/10230/169085/332148/334000`, `fit/sta.summary`.
6. **Testbenches + sim (agente de verificação):** criar `game_fsm_tb`, `angle_calc_tb`, `adxl345_spi_master_tb`, `adxl345_ctrl_tb`, `score_calc` 3-round, `seg7_decoder_tb`, `sync_debounce_edge_tb`, `clk_tick_gen_tb`, `top_angle_game_tb`; **naming `*_tb.v`**; script **`sim/Makefile`/`.do`**; instalar/apontar Questa ou usar Icarus; verificar **PASS/FAIL**; limpar `backup/`, `*.vvp`, `output_files`.

---

## Resumo (≤10 linhas)

- **Conclusão ≈ 35%.** Infra básica sintetizável (`sync_debounce_edge`,`clk_tick_gen`,`lfsr_rng`,`score_calc`,`bin2bcd`,`seg7_decoder`, top + QSF/PF/SDC) **compila (0 erros) e 4 testbenches passam** no Icarus e no Quartus Lite 25.1std; porém **falta a metade central da spec**.
- **Bloqueios principais:** (a) **nenhuma interface ADXL345/`angle_calc`** — ângulo vem de switches; (b) **pinagem não atribuída + device C6GES vs C7G + `CLOCK_50` vs `MAX10_CLK1_50`**; (c) **falha de timing a 50 MHz (Fmax 8.6 MHz, slack −108 ns)** por `score_calc` combinacional; (d) **FSM de 3 estados sem `game_fsm`/3 s/10 s/3 rodadas/FINAL**; (e) **latches em `score_calc`** + CDC/reset + `score=1000→000` + `KEY`/`SW` swap + top `angles_game_top`≠`top_angle_game`.
- **Principal dependência bloqueante:** ausência total da cadeia do sensor ADXL345 (SPI + init + `DATAX0` + `angle_calc`), que impede validação do sensor e o requisito central do jogo.
- **Primeira ação recomendada:** implementar `adxl345_spi_master`+`adxl345_ctrl`+`angle_calc`, ligar `GSENSOR_*`, e renomear top p/ `top_angle_game`; em paralelo adicionar **pin assignments** e **pipelining** do score para restaurar timing a 50 MHz.
- **Quartus:** não no PATH, mas Lite 25.1std em `~/altera_lite/25.1std/quartus/bin/quartus_sh`; compilado em cópia temporária, **0 erros/47 warnings**, **2.600 LEs/167 regs/71 pins/16 mults**, timing **não atendido**; **`quartus_sh` real disponível para re-validar** após correções.
