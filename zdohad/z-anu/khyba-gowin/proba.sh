#!/bin/sh
# Ужиток: GW_SH=.../gw_sh sh proba.sh ТЕКА             сума зсувів
#         GW_SH=.../gw_sh sh proba.sh ТЕКА dobutky     сума добутків
set -eu
here=$(cd "$(dirname "$0")" && pwd); mkdir -p "$1"; cp "$here/${2:-.}"/*.sv "$1/"; cd "$1"
printf 'set_device -name GW5A-25A GW5A-LV25MG121NC1/I0\nset_option -verilog_std sysv2017\nset_option -top_module t\nadd_file "t.sv"\nrun syn\n' > build.tcl
"$GW_SH" build.tcl > gowin.log 2>&1
cp "$(dirname "$GW_SH")/../simlib/gw5a/prim_sim.v" .
iverilog -g2012 -s tb -o ours.vvp t.sv tb.sv; echo "сам запис:"; vvp ours.vvp
iverilog -g2012 -DGOWIN -s tb -o gowin.vvp "$(find impl -name '*.vg' | head -n 1)" prim_sim.v tb.sv; echo "після Gowin:"; vvp gowin.vvp
