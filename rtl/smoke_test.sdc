# smoke_test.sdc - constraints for the smoke_test revision (DE10-Lite)
# Clock: MAX10_CLK1_50 = 50 MHz (20 ns)
# KEY/SW sao assincronos; HEX/LEDR sao saidas lentas.

create_clock -name {MAX10_CLK1_50} -period 20.000 [get_ports MAX10_CLK1_50]

derive_clock_uncertainty

set_false_path -from [get_ports KEY]
set_false_path -from [get_ports SW]

set_false_path -to [get_ports HEX0]
set_false_path -to [get_ports HEX1]
set_false_path -to [get_ports HEX2]
set_false_path -to [get_ports HEX3]
set_false_path -to [get_ports HEX4]
set_false_path -to [get_ports HEX5]
set_false_path -to [get_ports LEDR]
