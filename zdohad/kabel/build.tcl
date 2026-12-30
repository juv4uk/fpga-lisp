set_device -name GW5A-25A GW5A-LV25MG121NC1/I0
set_option -verilog_std sysv2017
set_option -top_module link
set_option -use_cpu_as_gpio 1
set_option -use_sspi_as_gpio 1
add_file "link.sv"
add_file "link.cst"
add_file "link.sdc"
run all
