# .sdc - constraints for DE10-Lite (MAX 10 10M50DAF484C6GES)
# Reference: https://www.altera.com/literature/ug/qts-DE10-Lite.html

create_clock -name {CLOCK_50} -period 20.000 [get_ports CLOCK_50]

derive_clock_uncertainty

# Full pin assignments require Quartus with correct DE10-Lite package pins.
