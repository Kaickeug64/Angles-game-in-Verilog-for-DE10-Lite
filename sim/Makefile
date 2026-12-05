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
BUILD    := build

.PHONY: all clean demo

demo:
	@mkdir -p $(BUILD)
	$(IVERILOG) -g2001 -o $(BUILD)/tb_demo_partida.vvp -s tb_demo_partida $(RTL) $(ROOT)/tb/tb_demo_partida.v
	$(VVP) $(BUILD)/tb_demo_partida.vvp

all:
	@mkdir -p $(BUILD)
	@fail=0; total=0; \
	for tbfile in $(TB); do \
	    name=$$(basename $${tbfile%.v}); \
	    total=$$((total+1)); \
	    echo "=== Compilando $$tbfile ==="; \
	    if ! $(IVERILOG) -g2001 -o $(BUILD)/$$name.vvp -s $$name $(RTL) $$tbfile; then \
	        echo "FALHA DE COMPILACAO: $$tbfile"; fail=$$((fail+1)); continue; \
	    fi; \
	    echo "=== Executando $$name ==="; \
	    if ! $(VVP) $(BUILD)/$$name.vvp; then \
	        echo "FALHA DE EXECUCAO: $$name"; fail=$$((fail+1)); continue; \
	    fi; \
	    echo "OK: $$name"; \
	done; \
	echo ""; \
	echo "========================================"; \
	echo "  Testbenches: $$total total, $$fail falharam"; \
	echo "========================================"; \
	test $$fail -eq 0

clean:
	rm -rf $(BUILD)
