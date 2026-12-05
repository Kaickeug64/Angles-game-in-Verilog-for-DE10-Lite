# -------------------------------------------------------------------------- #
# Pin assignments for DE10-Lite (MAX 10 10M50DAF484C7G)
# Source (Golden Top / Terasic System Builder .qsf):
#   /home/kaick/Área de trabalho/UFLA/2semestre/LabCircuitosDigitais/
#     for_example_restored/for_example.qsf
#
# IO standard for all user I/O on DE10-Lite: 3.3-V LVTTL
# -------------------------------------------------------------------------- #

# ---------- Clock ----------
set_location_assignment PIN_P11 -to MAX10_CLK1_50 ; # Golden Top .qsf: MAX10_CLK1_50 -> PIN_P11
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to MAX10_CLK1_50

# ---------- KEY [1:0] ----------
set_location_assignment PIN_B8  -to {KEY[0]} ; # Golden Top .qsf: KEY[0] -> PIN_B8
set_location_assignment PIN_A7  -to {KEY[1]} ; # Golden Top .qsf: KEY[1] -> PIN_A7
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {KEY[0]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {KEY[1]}

# ---------- SW [9:0] ----------
set_location_assignment PIN_C10 -to {SW[0]} ; # Golden Top .qsf: SW[0] -> PIN_C10
set_location_assignment PIN_C11 -to {SW[1]} ; # Golden Top .qsf: SW[1] -> PIN_C11
set_location_assignment PIN_D12 -to {SW[2]} ; # Golden Top .qsf: SW[2] -> PIN_D12
set_location_assignment PIN_C12 -to {SW[3]} ; # Golden Top .qsf: SW[3] -> PIN_C12
set_location_assignment PIN_A12 -to {SW[4]} ; # Golden Top .qsf: SW[4] -> PIN_A12
set_location_assignment PIN_B12 -to {SW[5]} ; # Golden Top .qsf: SW[5] -> PIN_B12
set_location_assignment PIN_A13 -to {SW[6]} ; # Golden Top .qsf: SW[6] -> PIN_A13
set_location_assignment PIN_A14 -to {SW[7]} ; # Golden Top .qsf: SW[7] -> PIN_A14
set_location_assignment PIN_B14 -to {SW[8]} ; # Golden Top .qsf: SW[8] -> PIN_B14
set_location_assignment PIN_F15 -to {SW[9]} ; # Golden Top .qsf: SW[9] -> PIN_F15
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {SW[0]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {SW[1]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {SW[2]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {SW[3]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {SW[4]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {SW[5]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {SW[6]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {SW[7]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {SW[8]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {SW[9]}

# ---------- HEX0 .. HEX5 [7:0] ----------
set_location_assignment PIN_C14  -to {HEX0[0]} ; # Golden Top .qsf: HEX0[0] -> PIN_C14
set_location_assignment PIN_E15  -to {HEX0[1]} ; # Golden Top .qsf: HEX0[1] -> PIN_E15
set_location_assignment PIN_C15  -to {HEX0[2]} ; # Golden Top .qsf: HEX0[2] -> PIN_C15
set_location_assignment PIN_C16  -to {HEX0[3]} ; # Golden Top .qsf: HEX0[3] -> PIN_C16
set_location_assignment PIN_E16  -to {HEX0[4]} ; # Golden Top .qsf: HEX0[4] -> PIN_E16
set_location_assignment PIN_D17  -to {HEX0[5]} ; # Golden Top .qsf: HEX0[5] -> PIN_D17
set_location_assignment PIN_C17  -to {HEX0[6]} ; # Golden Top .qsf: HEX0[6] -> PIN_C17
set_location_assignment PIN_D15  -to {HEX0[7]} ; # Golden Top .qsf: HEX0[7] -> PIN_D15

set_location_assignment PIN_C18  -to {HEX1[0]} ; # Golden Top .qsf: HEX1[0] -> PIN_C18
set_location_assignment PIN_D18  -to {HEX1[1]} ; # Golden Top .qsf: HEX1[1] -> PIN_D18
set_location_assignment PIN_E18  -to {HEX1[2]} ; # Golden Top .qsf: HEX1[2] -> PIN_E18
set_location_assignment PIN_B16  -to {HEX1[3]} ; # Golden Top .qsf: HEX1[3] -> PIN_B16
set_location_assignment PIN_A17  -to {HEX1[4]} ; # Golden Top .qsf: HEX1[4] -> PIN_A17
set_location_assignment PIN_A18  -to {HEX1[5]} ; # Golden Top .qsf: HEX1[5] -> PIN_A18
set_location_assignment PIN_B17  -to {HEX1[6]} ; # Golden Top .qsf: HEX1[6] -> PIN_B17
set_location_assignment PIN_A16  -to {HEX1[7]} ; # Golden Top .qsf: HEX1[7] -> PIN_A16

set_location_assignment PIN_B20  -to {HEX2[0]} ; # Golden Top .qsf: HEX2[0] -> PIN_B20
set_location_assignment PIN_A20  -to {HEX2[1]} ; # Golden Top .qsf: HEX2[1] -> PIN_A20
set_location_assignment PIN_B19  -to {HEX2[2]} ; # Golden Top .qsf: HEX2[2] -> PIN_B19
set_location_assignment PIN_A21  -to {HEX2[3]} ; # Golden Top .qsf: HEX2[3] -> PIN_A21
set_location_assignment PIN_B21  -to {HEX2[4]} ; # Golden Top .qsf: HEX2[4] -> PIN_B21
set_location_assignment PIN_C22  -to {HEX2[5]} ; # Golden Top .qsf: HEX2[5] -> PIN_C22
set_location_assignment PIN_B22  -to {HEX2[6]} ; # Golden Top .qsf: HEX2[6] -> PIN_B22
set_location_assignment PIN_A19  -to {HEX2[7]} ; # Golden Top .qsf: HEX2[7] -> PIN_A19

set_location_assignment PIN_F21  -to {HEX3[0]} ; # Golden Top .qsf: HEX3[0] -> PIN_F21
set_location_assignment PIN_E22  -to {HEX3[1]} ; # Golden Top .qsf: HEX3[1] -> PIN_E22
set_location_assignment PIN_E21  -to {HEX3[2]} ; # Golden Top .qsf: HEX3[2] -> PIN_E21
set_location_assignment PIN_C19  -to {HEX3[3]} ; # Golden Top .qsf: HEX3[3] -> PIN_C19
set_location_assignment PIN_C20  -to {HEX3[4]} ; # Golden Top .qsf: HEX3[4] -> PIN_C20
set_location_assignment PIN_D19  -to {HEX3[5]} ; # Golden Top .qsf: HEX3[5] -> PIN_D19
set_location_assignment PIN_E17  -to {HEX3[6]} ; # Golden Top .qsf: HEX3[6] -> PIN_E17
set_location_assignment PIN_D22  -to {HEX3[7]} ; # Golden Top .qsf: HEX3[7] -> PIN_D22

set_location_assignment PIN_F18  -to {HEX4[0]} ; # Golden Top .qsf: HEX4[0] -> PIN_F18
set_location_assignment PIN_E20  -to {HEX4[1]} ; # Golden Top .qsf: HEX4[1] -> PIN_E20
set_location_assignment PIN_E19  -to {HEX4[2]} ; # Golden Top .qsf: HEX4[2] -> PIN_E19
set_location_assignment PIN_J18  -to {HEX4[3]} ; # Golden Top .qsf: HEX4[3] -> PIN_J18
set_location_assignment PIN_H19  -to {HEX4[4]} ; # Golden Top .qsf: HEX4[4] -> PIN_H19
set_location_assignment PIN_F19  -to {HEX4[5]} ; # Golden Top .qsf: HEX4[5] -> PIN_F19
set_location_assignment PIN_F20  -to {HEX4[6]} ; # Golden Top .qsf: HEX4[6] -> PIN_F20
set_location_assignment PIN_F17  -to {HEX4[7]} ; # Golden Top .qsf: HEX4[7] -> PIN_F17

set_location_assignment PIN_J20  -to {HEX5[0]} ; # Golden Top .qsf: HEX5[0] -> PIN_J20
set_location_assignment PIN_K20  -to {HEX5[1]} ; # Golden Top .qsf: HEX5[1] -> PIN_K20
set_location_assignment PIN_L18  -to {HEX5[2]} ; # Golden Top .qsf: HEX5[2] -> PIN_L18
set_location_assignment PIN_N18  -to {HEX5[3]} ; # Golden Top .qsf: HEX5[3] -> PIN_N18
set_location_assignment PIN_M20  -to {HEX5[4]} ; # Golden Top .qsf: HEX5[4] -> PIN_M20
set_location_assignment PIN_N19  -to {HEX5[5]} ; # Golden Top .qsf: HEX5[5] -> PIN_N19
set_location_assignment PIN_N20  -to {HEX5[6]} ; # Golden Top .qsf: HEX5[6] -> PIN_N20
set_location_assignment PIN_L19  -to {HEX5[7]} ; # Golden Top .qsf: HEX5[7] -> PIN_L19

set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {HEX0[0]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {HEX0[1]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {HEX0[2]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {HEX0[3]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {HEX0[4]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {HEX0[5]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {HEX0[6]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {HEX0[7]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {HEX1[0]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {HEX1[1]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {HEX1[2]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {HEX1[3]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {HEX1[4]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {HEX1[5]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {HEX1[6]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {HEX1[7]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {HEX2[0]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {HEX2[1]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {HEX2[2]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {HEX2[3]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {HEX2[4]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {HEX2[5]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {HEX2[6]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {HEX2[7]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {HEX3[0]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {HEX3[1]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {HEX3[2]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {HEX3[3]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {HEX3[4]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {HEX3[5]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {HEX3[6]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {HEX3[7]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {HEX4[0]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {HEX4[1]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {HEX4[2]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {HEX4[3]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {HEX4[4]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {HEX4[5]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {HEX4[6]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {HEX4[7]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {HEX5[0]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {HEX5[1]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {HEX5[2]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {HEX5[3]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {HEX5[4]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {HEX5[5]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {HEX5[6]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {HEX5[7]}

# ---------- LEDR [9:0] ----------
set_location_assignment PIN_A8  -to {LEDR[0]} ; # Golden Top .qsf: LEDR[0] -> PIN_A8
set_location_assignment PIN_A9  -to {LEDR[1]} ; # Golden Top .qsf: LEDR[1] -> PIN_A9
set_location_assignment PIN_A10 -to {LEDR[2]} ; # Golden Top .qsf: LEDR[2] -> PIN_A10
set_location_assignment PIN_B10 -to {LEDR[3]} ; # Golden Top .qsf: LEDR[3] -> PIN_B10
set_location_assignment PIN_D13 -to {LEDR[4]} ; # Golden Top .qsf: LEDR[4] -> PIN_D13
set_location_assignment PIN_C13 -to {LEDR[5]} ; # Golden Top .qsf: LEDR[5] -> PIN_C13
set_location_assignment PIN_E14 -to {LEDR[6]} ; # Golden Top .qsf: LEDR[6] -> PIN_E14
set_location_assignment PIN_D14 -to {LEDR[7]} ; # Golden Top .qsf: LEDR[7] -> PIN_D14
set_location_assignment PIN_A11 -to {LEDR[8]} ; # Golden Top .qsf: LEDR[8] -> PIN_A11
set_location_assignment PIN_B11 -to {LEDR[9]} ; # Golden Top .qsf: LEDR[9] -> PIN_B11
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {LEDR[0]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {LEDR[1]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {LEDR[2]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {LEDR[3]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {LEDR[4]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {LEDR[5]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {LEDR[6]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {LEDR[7]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {LEDR[8]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {LEDR[9]}

# ---------- GSENSOR (ADXL345, SPI mode 3) ----------
set_location_assignment PIN_AB16 -to GSENSOR_CS_N  ; # Golden Top .qsf: GSENSOR_CS_N -> PIN_AB16
set_location_assignment PIN_AB15 -to GSENSOR_SCLK  ; # Golden Top .qsf: GSENSOR_SCLK -> PIN_AB15
set_location_assignment PIN_V11  -to GSENSOR_SDI   ; # Golden Top .qsf: GSENSOR_SDI -> PIN_V11
set_location_assignment PIN_V12  -to GSENSOR_SDO   ; # Golden Top .qsf: GSENSOR_SDO -> PIN_V12
set_location_assignment PIN_Y14  -to {GSENSOR_INT[1]}  ; # Golden Top .qsf: GSENSOR_INT[1] -> PIN_Y14
set_location_assignment PIN_Y13  -to {GSENSOR_INT[2]}  ; # Golden Top .qsf: GSENSOR_INT[2] -> PIN_Y13
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to GSENSOR_CS_N
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to GSENSOR_SCLK
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to GSENSOR_SDI
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to GSENSOR_SDO
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {GSENSOR_INT[1]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {GSENSOR_INT[2]}
