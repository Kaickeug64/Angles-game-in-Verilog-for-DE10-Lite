# smoke_test.sdc - constraints for the smoke_test revision (DE10-Lite)
# Clock: MAX10_CLK1_50 = 50 MHz (20 ns)
# KEY/SW sao assincronos; HEX/LEDR sao saidas lentas.
# Barramentos exigem o curinga [*] no get_ports (KEY[1:0], SW[9:0],
# HEX*[7:0], LEDR[9:0]); sem ele o Quartus 25.1 ignora o set_false_path
# (Warnings 332174/332049: filtro nao casa, colecao vazia).

create_clock -name {MAX10_CLK1_50} -period 20.000 [get_ports MAX10_CLK1_50]

derive_clock_uncertainty

set_false_path -from [get_ports {KEY[*]}]
set_false_path -from [get_ports {SW[*]}]

set_false_path -to [get_ports {HEX0[*]}]
set_false_path -to [get_ports {HEX1[*]}]
set_false_path -to [get_ports {HEX2[*]}]
set_false_path -to [get_ports {HEX3[*]}]
set_false_path -to [get_ports {HEX4[*]}]
set_false_path -to [get_ports {HEX5[*]}]
set_false_path -to [get_ports {LEDR[*]}]
