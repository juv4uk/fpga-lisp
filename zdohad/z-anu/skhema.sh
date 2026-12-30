#!/bin/sh
# Функція work програми на Anu стає схемою для плати. Перевіряє її в симуляторі, далі складає project.fs.
# Ужиток: ANU=anu ANU_REPO=../../../anu sh skhema.sh dark.anu ТЕКА [РОБІТНИКІВ]    потрібні iverilog і gw_sh (GW_SH)
# Без GW_SH лише перевіряє. Складання триває кілька хвилин.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
source=$1; work=$2; many=${3:-32}; anu=${ANU:-anu}
together=${ANU_REPO:?тека сховища anu}/examples/together
mkdir -p "$work"
"$anu" build "$together/verilog.anu" "$work/verilog.exe"
"$work/verilog.exe" < "$source" > "$work/work.sv"
cp "$together/farm.sv" "$together/tb.sv" "$here/../nebo/krany.sv" "$here/tb-range.sv" "$here/range.cst" "$here/range.sdc" "$work/"
sed "s/parameter N = 32/parameter N = $many/" "$here/range.sv" > "$work/range.sv"
"$anu" run "$source" | tr -d '\r' > "$work/expected"
cd "$work"
iverilog -g2012 -s tb -o one.vvp work.sv tb.sv
vvp one.vvp | grep -E '^[01] ' > circuit
cmp expected circuit && echo "симулятор: 64 відповіді ті самі"
[ -n "${GW_SH:-}" ] || exit 0
{
    echo 'set_device -name GW5A-25A GW5A-LV25MG121NC1/I0'
    echo 'set_option -verilog_std sysv2017'
    echo 'set_option -top_module range'
    for pin in cpu sspi mspi i2c; do echo "set_option -use_${pin}_as_gpio 1"; done
    for file in work.sv farm.sv krany.sv range.sv range.cst range.sdc; do echo "add_file \"$file\""; done
    echo 'run all'
} > build.tcl
"$GW_SH" build.tcl
