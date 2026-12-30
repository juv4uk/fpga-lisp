#!/bin/sh
# Перевіряє схеми Здогаду без плати: симулятор проти Anu.
# Ужиток: ANU=anu ANU_REPO=сховище/anu sh perevirka.sh ЧАСТИНА ТЕКА
#   ЧАСТИНА: oko | nebo | oko-anu | kabel | pamiat | anu | hotove    потрібен Icarus Verilog
set -eu
here=$(cd "$(dirname "$0")" && pwd)
part=$1; mkdir -p "$2"; work=$(cd "$2" && pwd)
# Рядок мусить бути; інакше показати, що було.
must() { grep -Eq "$1" "$2" || { echo "НЕ ТЕ, чекали: $1"; tail -n 12 "$2"; exit 1; }; echo "добре: $(grep -E "$1" "$2" | tail -n 1)"; }
sky() {
    "$ANU" check "$here/nebo-probne.anu"; "$ANU" build "$here/nebo-probne.anu" "$work/sky.exe"
    "$work/sky.exe" > "$work/sky.u8"
    sh "$here/oko/zvirka.sh" "$ANU_REPO/examples/zdohad/next.anu" "$ANU" "$work"
}
case $part in
oko)
    sky; "$work/kadry.exe" < "$work/sky.u8" > "$work/truth.txt"
    cp "$here"/oko/*.sv "$here"/oko/*.sh "$work/"; cd "$work"
    sh sim.sh 3 64 > oko.txt; must 'кадрів 1, точок [1-9][0-9]*, розбіжних 0, зайвих у Anu 0, не влізло 0,' oko.txt
    sh sim-rows.sh > rows.txt; must 'хибних точок околу 0, відповідей [1-9][0-9]*, розбіжних з Anu 0, не влізло 0,' rows.txt
    ;;
nebo)
    sky; cp -r "$here/oko" "$here/nebo" "$work/"; cd "$work"
    # Прохід по трьох кадрах: лічби мають бути ті самі, що й в Anu.
    sh nebo/sim.sh 3 1 > board.txt
    must 'хибних слів після кабелю 0$' board.txt
    must 'порушень часу 0 0,' board.txt
    "$work/nebo.exe" 3 < sky.u8 | tr -d '\r' | head -n 1 > anu.txt
    want=$(printf '%08X0000%08X' $(cut -d' ' -f2,3 anu.txt))
    must "$want" board.txt
    ;;
oko-anu)
    # Те саме око, але схему з програми на Anu робить транслятор.
    sky; "$ANU" build "$ANU_REPO/examples/zdohad/eye.anu" "$work/eye.exe"
    "$work/kadry.exe" < "$work/sky.u8" | tr -d '\r' > "$work/truth.txt"
    "$work/eye.exe" < "$work/sky.u8" | tr -d '\r' > "$work/eye.txt"
    cmp "$work/truth.txt" "$work/eye.txt"; echo "добре: eye.anu каже те саме, що next.anu, точок $(wc -l < "$work/eye.txt")"
    cp -r "$here/oko" "$here/nebo" "$here/oko-anu" "$work/"; cd "$work"
    sh oko-anu/oko.sh "$ANU" "$ANU_REPO" oko.sv
    for lazy in 0 1; do
        iverilog -g2012 -P tb.ROWS=16 -P tb.LAZY=$lazy -s tb -o eye.vvp oko.sv oko-anu/tb.sv; vvp eye.vvp > eye-sv.txt
        must 'точок [1-9][0-9]*, хибних 0, зупинок 0,' eye-sv.txt
    done
    sh nebo/sim.sh 3 1 oko.sv > board.txt
    "$work/nebo.exe" 3 < sky.u8 | tr -d '\r' | head -n 1 > anu.txt
    must "$(printf '%08X0000%08X' $(cut -d' ' -f2,3 anu.txt))" board.txt
    ;;
kabel)
    cp "$here"/kabel/*.sv "$here"/kabel/sim.sh "$work/"; cd "$work"
    sh sim.sh > kabel.txt
    [ "$(grep -c 'вниз: хибних 0,' kabel.txt)" = 8 ] || { cat kabel.txt; exit 1; }
    # Угору навмисно не дослано один байт: плата мусить помітити саме одну хибу.
    [ "$(grep -c 'вгору: U .* 00000001$' kabel.txt)" = 8 ] || { cat kabel.txt; exit 1; }
    echo "добре: вісім швидкостей, вниз без хиб, вгору помічено навмисну"; cat kabel.txt
    ;;
pamiat)
    cp "$here"/pamiat/*.sv "$here"/pamiat/*.sh "$work/"; cd "$work"
    sh all.sh > pamiat.txt; cat pamiat.txt
    # Ціла пам'ять без хиб, а кожну зіпсовану перевірка мусить упізнати.
    must '^sound: .* e0 00000000 e1 00000000 .*rules 0 0 ' pamiat.txt
    must '^none: .* e0 0*[1-9][0-9]* e1 0*[1-9][0-9]* ' pamiat.txt
    must '^one-chip: .* e0 00000000 e1 0*[1-9][0-9]* ' pamiat.txt
    must '^half-size: .* e0 0*[1-9][0-9]* ' pamiat.txt
    must '^stuck-bit-4: .* e1 0*[1-9][0-9]* .*b1 0010 ' pamiat.txt
    ;;
anu)
    sh "$here/z-anu/skhema.sh" "$here/z-anu/dark.anu" "$work/pipe" pipe
    sh "$here/z-anu/skhema.sh" "$ANU_REPO/examples/together/dark.anu" "$work/pipe2" pipe
    sh "$here/z-anu/skhema.sh" "$here/z-anu/dark.anu" "$work/dark" 4
    sh "$here/z-anu/skhema.sh" "$ANU_REPO/examples/together/work.anu" "$work/work" 4
    ;;
hotove)
    cd "$here/hotove"; sed -n 's/^\([0-9a-f]\{64\}\)  /\1  /p' README.md | sha256sum -c -
    ;;
*) echo "нема такої частини: $part"; exit 2 ;;
esac
