set_device -name GW5A-25A GW5A-LV25MG121NC1/I0
set_option -use_cpu_as_gpio 1
set_option -use_sspi_as_gpio 1
set_option -use_mspi_as_gpio 1
set_option -use_i2c_as_gpio 1
set_option -verilog_std sysv2017
add_file "uart.sv"
add_file "memtest.sv"
add_file "memtest.cst"
add_file "memtest.sdc"
run all
