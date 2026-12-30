#!/bin/sh
# Функція work програми на Anu стає схемою для плати. Перевіряє її в симуляторі, далі складає project.fs.
# Ужиток: ANU=anu ANU_REPO=../../../anu sh skhema.sh dark.anu ТЕКА pipe            конвеєр: запитання щотакту
#         ANU=anu ANU_REPO=../../../anu sh skhema.sh ../../../anu/examples/together/work.anu ТЕКА 32    стільки робітників поруч
# Потрібні iverilog і gw_sh (GW_SH). Без GW_SH лише перевіряє. Складання триває кілька хвилин.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
source=$1; work=$2; many=${3:-32}; anu=${ANU:-anu}
together=${ANU_REPO:?тека сховища anu}/examples/together
mkdir -p "$work"
translator=verilog; [ "$many" != pipe ] || translator=pipe
"$anu" build "$together/$translator.anu" "$work/$translator.exe"
cp "$together/farm.sv" "$together/tb-farm.sv" "$here/../nebo/krany.sv" "$here/tb-plata.sv" "$here/range.cst" "$here/range.sdc" "$work/"
"$anu" run "$source" | tr -d '\r' > "$work/expected"
units=farm.sv; define=FARM; count=$many; ask=256
if [ "$many" = pipe ]; then units=; define=PIPE; count=1; ask=4096; fi
"$work/$translator.exe" < "$source" > "$work/work.sv"
{ echo "\`define $define"; sed "s/parameter N = 32/parameter N = $count/" "$here/range.sv"; } > "$work/range.sv"
cd "$work"
iverilog -g2012 -D$define -s tb -o one.vvp work.sv farm.sv tb-farm.sv
vvp one.vvp | grep -E '^[01] ' > circuit
cmp expected circuit && echo "симулятор: 64 відповіді ті самі, що в Anu"
[ -n "${GW_SH:-}" ] || exit 0
{
    echo 'set_device -name GW5A-25A GW5A-LV25MG121NC1/I0'
    echo 'set_option -verilog_std sysv2017'
    echo 'set_option -top_module range'
    for pin in cpu sspi mspi i2c; do echo "set_option -use_${pin}_as_gpio 1"; done
    for file in work.sv $units krany.sv range.sv range.cst range.sdc; do echo "add_file \"$file\""; done
    echo 'run all'
} > build.tcl
rm -f impl/pnr/project.fs
"$GW_SH" build.tcl > gowin.log 2>&1 || true
[ -s impl/pnr/project.fs ] || { tail -n 20 gowin.log; exit 1; }
# Gowin часом складає не те, що написано (див. khyba-gowin), тож перевіряємо і його власний наслідок.
prim=$(dirname "$GW_SH")/../simlib/gw5a/prim_sim.v; cp "$prim" prim_sim.v
iverilog -g2012 -P tb.D=13 -P tb.C=$ask -s tb -o ours.vvp work.sv $units krany.sv range.sv tb-plata.sv
iverilog -g2012 -DGOWIN -P tb.D=13 -P tb.C=$ask -s tb -o gowin.vvp impl/gwsynthesis/project.vg prim_sim.v tb-plata.sv
vvp ours.vvp | head -n 1 | cut -c1-32 > ours; vvp gowin.vvp | head -n 1 | cut -c1-32 > gowin
grep -Eq '^[0-9A-F]{32}$' ours
cmp ours gowin && echo "складене Gowin рахує те саме, запитань $ask"
