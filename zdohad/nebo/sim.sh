#!/bin/sh
# Уся схема з уявною пам'яттю. Поруч треба sky.u8, не менше ніж FRAMES кадрів.
# Usage: sh sim.sh [FRAMES [PASSES [OKO.sv]]]      OKO.sv: око, складене з Anu; без нього написане руками
d=$(dirname "$0")
eye="$d/../oko/guess.sv"; [ $# -lt 3 ] || eye="-DOKO_ANU $3"
iverilog -g2012 -P tb.FRAMES=${1:-3} -P tb.PASSES=${2:-1} -o /tmp/nebo-$1-$2.vvp -s tb "$d/sdram.sv" "$d/krany.sv" "$d/nebo.sv" "$d/tb.sv" $eye "$d/../oko/rows.sv" && vvp /tmp/nebo-$1-$2.vvp
