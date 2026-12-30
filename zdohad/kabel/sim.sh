iverilog -g2012 -o /tmp/link.vvp -s tb link.sv tb.sv && timeout 60 vvp /tmp/link.vvp
