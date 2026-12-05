# sensor_test.sdc - constraints for the sensor_test revisions (DE10-Lite)
# Clock: MAX10_CLK1_50 = 50 MHz (20 ns)
# KEY/SW/GSENSOR_INT are asynchronous inputs; HEX/LEDR/GSENSOR_* are slow outputs.
# GSENSOR_SDI is bidirectional (3-wire SDIO) - false path both ways is not
# applicable to an inout in this form; the internal SPI timing is guaranteed
# by the 1,92 MHz divider generated from the 50 MHz clock.

create_clock -name {MAX10_CLK1_50} -period 20.000 [get_ports MAX10_CLK1_50]

derive_clock_uncertainty

set_false_path -from [get_ports KEY]
set_false_path -from [get_ports SW]
set_false_path -from [get_ports GSENSOR_INT]

set_false_path -to [get_ports HEX0]
set_false_path -to [get_ports HEX1]
set_false_path -to [get_ports HEX2]
set_false_path -to [get_ports HEX3]
set_false_path -to [get_ports HEX4]
set_false_path -to [get_ports HEX5]
set_false_path -to [get_ports LEDR]
set_false_path -to [get_ports GSENSOR_CS_N]
set_false_path -to [get_ports GSENSOR_SCLK]
set_false_path -to [get_ports GSENSOR_SDI]
