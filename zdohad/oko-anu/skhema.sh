#!/bin/sh
# Від eye.anu до файлу для плати: око з пам'яттю неба. Триває кілька хвилин.
# Usage: ANU=anu ANU_REPO=сховище/anu GW_SH=.../gw_sh sh skhema.sh ТЕКА      у теці треба sky.u8 і truth.txt (perevirka.sh oko-anu)
set -eu
here=$(cd "$(dirname "$0")" && pwd); work=$1; anu=${ANU:-anu}
cd "$work"
sh "$here/oko.sh" "$anu" "${ANU_REPO:?тека сховища anu}" oko.sv
cp "$here/../oko/rows.sv" "$here/../nebo/sdram.sv" "$here/../nebo/krany.sv" "$here/../nebo/nebo.cst" "$here/../nebo/nebo.sdc" .
{ echo '`define OKO_ANU'; cat "$here/../nebo/nebo.sv"; } > nebo.sv
part() { printf 'set_device -name GW5A-25A GW5A-LV25MG121NC1/I0\nset_option -verilog_std sysv2017\nset_option -top_module %s\n' "$1"; }
# Спершу саме око: чи Gowin склав те, що написано. Початок неба крізь його власний наслідок.
mkdir -p samo
{ part pipe; echo 'add_file "../oko.sv"'; echo 'run syn'; } > samo/build.tcl
( cd samo; "$GW_SH" build.tcl > gowin.log 2>&1 || { tail -n 20 gowin.log; exit 1; } )
cp "$(dirname "$GW_SH")/../simlib/gw5a/prim_sim.v" .
iverilog -g2012 -DGOWIN -P tb.ROWS=1 -P tb.COLS=16 -s tb -o samo.vvp samo/impl/gwsynthesis/project.vg prim_sim.v "$here/tb.sv"
vvp samo.vvp > samo.txt; cat samo.txt
grep -Eq 'точок [1-9][0-9]*, хибних 0, зупинок 0,' samo.txt
{
    part nebo
    for pin in cpu sspi mspi i2c; do echo "set_option -use_${pin}_as_gpio 1"; done
    for file in oko.sv rows.sv sdram.sv krany.sv nebo.sv nebo.cst nebo.sdc; do echo "add_file \"$file\""; done
    echo 'run all'
} > build.tcl
rm -f impl/pnr/project.fs
"$GW_SH" build.tcl > gowin.log 2>&1 || true
[ -s impl/pnr/project.fs ] || { tail -n 20 gowin.log; exit 1; }
grep -hE '^  (Logic|Register|BSRAM|DSP) ' impl/pnr/project.rpt.txt
echo "готово: $PWD/impl/pnr/project.fs"
