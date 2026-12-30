iverilog -g2012 -o /tmp/mt_$1.vvp $2 -s tb uart.sv memtest.sv tb.sv 2>&1 | head -12 && echo "$1: $(timeout 50 vvp /tmp/mt_$1.vvp | grep broken | tail -1)"
