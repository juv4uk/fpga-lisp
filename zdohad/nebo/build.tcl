set_device -name GW5A-25A GW5A-LV25MG121NC1/I0
set_option -verilog_std sysv2017
set_option -top_module nebo
set_option -use_cpu_as_gpio 1
set_option -use_sspi_as_gpio 1
set_option -use_mspi_as_gpio 1
set_option -use_i2c_as_gpio 1
add_file "../oko/guess.sv"
add_file "../oko/rows.sv"
add_file "sdram.sv"
add_file "krany.sv"
add_file "nebo.sv"
add_file "nebo.cst"
add_file "nebo.sdc"
run all
