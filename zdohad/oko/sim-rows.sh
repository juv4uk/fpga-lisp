#!/bin/sh
# Рядки неба й око разом, один кадр. Поруч треба sky.u8 і truth.txt від kadry.exe.
iverilog -g2012 -o /tmp/rows.vvp -s tb rows.sv guess.sv tb-rows.sv && vvp /tmp/rows.vvp
