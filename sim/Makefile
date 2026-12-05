# sim/Makefile
# Executa todos os testbenches tb/tb_*.v usando Icarus Verilog.
# Gera erro se algum testbench falhar.
#
# Uso:  make -C sim          (roda todos)
#       make -C sim clean    (limpa artefatos)

.DEFAULT_GOAL := all

IVERILOG ?= iverilog
VVP      ?= vvp

ROOT     := ..
RTL      := $(wildcard $(ROOT)/rtl/*.v)
TB       := $(wildcard $(ROOT)/tb/tb_*.v)
# RTL + modelo comportamental do ADXL345 (tb/adxl345_model.v, usado pelos
# tb_adxl345_*; os demais TBs nao o instanciam, mas ele compila junto sem efeito)
MODEL    := $(ROOT)/tb/adxl345_model.v
BUILD    := build

.PHONY: all clean demo demo_sensor demo_humano

demo:
	@mkdir -p $(BUILD)
	$(IVERILOG) -g2001 -o $(BUILD)/tb_demo_partida.vvp -s tb_demo_partida $(RTL) $(ROOT)/tb/tb_demo_partida.v
	$(VVP) $(BUILD)/tb_demo_partida.vvp

# Demo do sistema com sensor: mesmo tb_demo_partida com -DDEMO_SENSOR
# (top USE_SENSOR=1 + modelo ADXL345), linhas [t=...] ESTADO rodada N
# HEX=[...] LEDR=... e VCD tb_demo_sensor.vcd.
demo_sensor:
	@mkdir -p $(BUILD)
	$(IVERILOG) -g2001 -DDEMO_SENSOR -o $(BUILD)/tb_demo_sensor.vvp -s tb_demo_partida $(RTL) $(MODEL) $(ROOT)/tb/tb_demo_partida.v
	$(VVP) $(BUILD)/tb_demo_sensor.vvp

# Partida "humana": debounce real de 20 ms com bounce em KEY/SW[0], angulo
# girando continuamente em PLAYING e confirmacao com player_lag. O log
# mostra WAIT_GEN e, por rodada, alvo/erro/t_ds/pontuacao.
demo_humano:
	@mkdir -p $(BUILD)
	$(IVERILOG) -g2001 -o $(BUILD)/tb_demo_humano.vvp -s tb_demo_humano $(RTL) $(MODEL) $(ROOT)/tb/tb_demo_humano.v
	$(VVP) $(BUILD)/tb_demo_humano.vvp

all:
	@mkdir -p $(BUILD)
	@fail=0; total=0; \
	for tbfile in $(TB); do \
	    name=$$(basename $${tbfile%.v}); \
	    total=$$((total+1)); \
	    echo "=== Compilando $$tbfile ==="; \
	    if ! $(IVERILOG) -g2001 -o $(BUILD)/$$name.vvp -s $$name $(RTL) $(MODEL) $$tbfile; then \
	        echo "FALHA DE COMPILACAO: $$tbfile"; fail=$$((fail+1)); continue; \
	    fi; \
	    echo "=== Executando $$name ==="; \
	    out=$$(mktemp); \
	    if ! $(VVP) $(BUILD)/$$name.vvp > $$out 2>&1; then \
	        cat $$out; echo "FALHA DE EXECUCAO: $$name"; fail=$$((fail+1)); rm -f $$out; continue; \
	    fi; \
	    cat $$out; \
	    if grep -q "FAIL" $$out; then \
	        echo "FALHA (FAIL impresso): $$name"; fail=$$((fail+1)); rm -f $$out; continue; \
	    fi; \
	    rm -f $$out; \
	    echo "OK: $$name"; \
	done; \
	echo ""; \
	echo "========================================"; \
	echo "  Testbenches: $$total total, $$fail falharam"; \
	echo "========================================"; \
	test $$fail -eq 0

clean:
	rm -rf $(BUILD)
