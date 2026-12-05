# .sdc - constraints for DE10-Lite (MAX 10 10M50DAF484C7G)
# Clock: MAX10_CLK1_50 = 50 MHz (periodo 20 ns)
# Entradas assincronas (KEY, SW, GSENSOR_INT) -> false_path de entrada
# Saidas lentas (HEX*, LEDR, GSENSOR_CS_N, GSENSOR_SCLK) -> false_path de saida

create_clock -name {MAX10_CLK1_50} -period 20.000 [get_ports MAX10_CLK1_50]

derive_clock_uncertainty

# ---------- Entradas assincronas ----------
set_false_path -from [get_ports KEY]
set_false_path -from [get_ports SW]
set_false_path -from [get_ports GSENSOR_INT]

# ---------- Saidas lentas ----------
set_false_path -to [get_ports HEX0]
set_false_path -to [get_ports HEX1]
set_false_path -to [get_ports HEX2]
set_false_path -to [get_ports HEX3]
set_false_path -to [get_ports HEX4]
set_false_path -to [get_ports HEX5]
set_false_path -to [get_ports LEDR]
set_false_path -to [get_ports GSENSOR_CS_N]
set_false_path -to [get_ports GSENSOR_SCLK]
