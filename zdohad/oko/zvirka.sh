#!/bin/sh
# Складає дві програми Anu, з якими звіряють око: правила точки беруться з самого next.anu, а не з копії.
# Usage: sh zvirka.sh NEXT.anu ANU.exe WORK
#   WORK/kadry.exe  < sky.u8 > truth.txt   відповіді на справжні кадри, для tb.sv
#   WORK/proba.exe                         лічба тієї ж вигаданої проби, що й у proba.sv
set -eu
next=$1; anu=$2; work=$3; here=$(cd "$(dirname "$0")" && pwd); mkdir -p "$work"
for p in kadry proba; do
    { echo "use system::u32_from_usize;"; tr -d '\r' < "$next" | awk -f "$here/pravyla.awk"; tr -d '\r' < "$here/$p-main.anu"; } > "$work/$p.anu"
    [ $p = kadry ] && sed -i '1d' "$work/$p.anu"
    [ $p = proba ] && sed -i '/^use system::read_some/d' "$work/$p.anu"
    "$anu" check "$work/$p.anu"; "$anu" build "$work/$p.anu" "$work/$p.exe"
done
