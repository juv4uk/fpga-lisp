#!/bin/sh
# Поруч треба sky.u8 (кадри 192x192) і truth.txt від kadry.exe. FRAMES не більше за 32.
iverilog -g2012 -P tb.FRAMES=${1:-3} -P tb.ROWS=${2:-64} -o /tmp/oko.vvp -s tb guess.sv tb.sv && vvp /tmp/oko.vvp
