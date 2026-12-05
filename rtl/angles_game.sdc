# .sdc - constraints for DE10-Lite (MAX 10 10M50DAF484C7G)
# Clock: MAX10_CLK1_50 = 50 MHz (periodo 20 ns)
# Entradas assincronas (KEY, SW, GSENSOR_INT) -> false_path de entrada
# Saidas lentas (HEX*, LEDR, GSENSOR_*) -> false_path de saida
#
# Pinos de barramento precisam do curinga [*] no get_ports: sem ele o
# Quartus 25.1 nao casa KEY/SW/HEX*/LEDR com KEY[1:0]/SW[9:0]/HEX*[7:0]/
# LEDR[9:0] (Warning 332174 "could not be matched with a port" + 332049
# "empty collection") e ignora o set_false_path inteiro. Escalares
# (GSENSOR_CS_N/SCLK/SDI/SDO) casam pelo nome puro.
# GSENSOR_SDI e' inout (SDIO em 3 fios): false_path nos dois sentidos —
# o timing interno do SPI vem do divisor de 1,92 MHz derivado do clock
# de 50 MHz, nao de paths de I/O para o chip.

create_clock -name {MAX10_CLK1_50} -period 20.000 [get_ports MAX10_CLK1_50]

derive_clock_uncertainty

# ---------- Entradas assincronas ----------
set_false_path -from [get_ports {KEY[*]}]
set_false_path -from [get_ports {SW[*]}]
set_false_path -from [get_ports {GSENSOR_INT[*]}]
set_false_path -from [get_ports GSENSOR_SDI]
set_false_path -from [get_ports GSENSOR_SDO]

# ---------- Saidas lentas ----------
set_false_path -to [get_ports {HEX0[*]}]
set_false_path -to [get_ports {HEX1[*]}]
set_false_path -to [get_ports {HEX2[*]}]
set_false_path -to [get_ports {HEX3[*]}]
set_false_path -to [get_ports {HEX4[*]}]
set_false_path -to [get_ports {HEX5[*]}]
set_false_path -to [get_ports {LEDR[*]}]
set_false_path -to [get_ports GSENSOR_CS_N]
set_false_path -to [get_ports GSENSOR_SCLK]
set_false_path -to [get_ports GSENSOR_SDI]
set_false_path -to [get_ports GSENSOR_SDO]
