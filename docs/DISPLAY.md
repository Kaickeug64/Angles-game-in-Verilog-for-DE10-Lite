# Layout final do display e LEDs — ANGLE GAME

Implementado em `rtl/angles_game_top.v`. Os displays `HEX0..HEX5` são ativos em
nível baixo (`seg7_decoder`), e o ponto decimal fica sempre apagado.

## Caracteres usados

| Código | Caractere |
|---:|---|
| 0..9 | dígitos |
| 10 | A |
| 11 | P |
| 12 | L |
| 13 | Y |
| 14 | r |
| 15 | S |
| 16 | c |
| 17 | - |
| 18 | branco |

## Layout por estado

| Estado | HEX5 | HEX4 | HEX3 | HEX2 | HEX1 | HEX0 |
|---|---|---|---|---|---|---|
| IDLE | branco | branco | P | L | A | Y |
| WAIT_GEN | r | rodada (1..3) | - | - | - | - |
| SHOW_TARGET | branco | branco | branco | alvo centena | alvo dezena | alvo unidade |
| PLAYING | alvo centena | alvo dezena | alvo unidade | ângulo centena | ângulo dezena | ângulo unidade |
| ROUND_RESULT (ângulos) | alvo centena | alvo dezena | alvo unidade | ângulo centena | ângulo dezena | ângulo unidade |
| ROUND_RESULT (pontuação) | branco | branco | pts milhar | pts centena | pts dezena | pts unidade |
| FINAL | S | c | total milhar | total centena | total dezena | total unidade |

- `ROUND_RESULT` alterna a cada 1 s entre os ângulos e a pontuação da rodada.
- Ângulos e alvo são sempre exibidos com 3 dígitos (zeros à esquerda).
- Com `player_valid=0` (sensor sem gravidade suficiente no plano, p.ex.
  placa deitada com o par XY), os dígitos do ângulo mostram `---` em
  `PLAYING` e na vista de ângulos do `ROUND_RESULT`; o jogo continua usando
  o último valor válido. Com `USE_SENSOR=0` (manual) `player_valid` é sempre 1.

## Modo calibração (`SW[9]`)

Vale em **qualquer estado** e não altera o estado do jogo (só o display):

| HEX5 | HEX4 | HEX3 | HEX2 | HEX1 | HEX0 |
|---|---|---|---|---|---|
| c | 1ª letra do par | 2ª letra do par | ângulo vivo centena | dezena | unidade |

- Par de eixos: `XY` (SW[8:7]=00 ou 11), `XZ` (01), `YZ` (10).
- Com `player_valid=0`, HEX2..0 mostram `---`.
- Serve para casar a convenção de eixos à montagem real com SW[8:7]/SW[5]/SW[6]
  sem recompilar (ver `docs/EIXOS.md`).
- Pontuação e total usam supressão de zeros à esquerda; o dígito da unidade é
  sempre mostrado (`0` aparece como `0`, `57` como `57`, `1000` como `1000`).
- O `S` do FINAL compartilha o padrão de 7 segmentos com o dígito `5`; a
  decodificação no testbench de demonstração resolve isso pelo estado FINAL.

## LEDs (`LEDR[9:0]`, ativos em alto)

| Estado | LEDR |
|---|---|
| PLAYING | barra de tempo: `10'h3FF << floor(t_ds/10)`. Começa com 10 LEDs acesos; apaga um por segundo; em 10 s fica apagada. |
| FINAL | `(10'h001 << floor(total/100)) - 1`: acende `total/100` LEDs (mínimo 0, máximo 10). |
| Demais | apagados. |

## Exemplo do log de demonstração

`[t=12.300 s] PLAYING rodada 2 HEX=[ 057 | 061 ] LEDR=1111100000`

O primeiro grupo é `HEX5..HEX3` (alvo) e o segundo `HEX2..HEX0` (ângulo vivo).
Em `PLAYING`, `LEDR=1111100000` indica 5 s decorridos (5 LEDs apagados).
