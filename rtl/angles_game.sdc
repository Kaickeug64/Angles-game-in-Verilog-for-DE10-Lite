# .sdc - constraints for DE10-Lite (MAX 10 10M50DAF484C6GES)
# Reference: https://www.altera.com/literature/ug/qts-DE10-Lite.html

create_clock -name {CLOCK_50} -period 20.000 [get_ports CLOCK_50]

# User pushbuttons (active low)
set_input_delay -clock [get_clocks CLOCK_50] [get_ports KEY]
set_output_delay -clock [get_clocks CLOCK_50] [get_ports LEDR]

# Switches
set_input_delay -clock [get_clocks CLOCK_50] [get_ports SW]

# Clock is the only critical constraint for simulation;
# full pin assignments require Quartus with correct package pins.