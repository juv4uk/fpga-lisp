#!/bin/sh
# Транслятор pipe.anu робить із програми eye.anu схему. Usage: sh oko.sh ANU.exe СХОВИЩЕ_ANU OKO.sv
set -eu
"$1" build "$2/examples/together/pipe.anu" "$3.pipe.exe"
case $3 in /*) made=$3 ;; *) made=./$3 ;; esac
"$made.pipe.exe" < "$2/examples/zdohad/eye.anu" > "$3"
head -n 1 "$3"
