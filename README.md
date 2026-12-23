<!-- vyshnia-logo -->
<h5 align="center"><samp>
&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;,-.&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;<br>
&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;/&nbsp;&nbsp;,'&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;<br>
&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;/&nbsp;&nbsp;/&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;<br>
&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;.--'.-'&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;<br>
&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;/&nbsp;&nbsp;.&nbsp;&nbsp;\&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;<br>
&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;|&nbsp;&nbsp;'&nbsp;.&nbsp;&nbsp;|&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;<br>
&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;\&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;/&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;<br>
&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`---'&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;<br>
&nbsp;.-~~~~~~~~~~~~~~~~~~~~~-.<br>
&nbsp;(&nbsp;&nbsp;~&nbsp;&nbsp;~&nbsp;&nbsp;~&nbsp;&nbsp;~&nbsp;&nbsp;~&nbsp;&nbsp;~&nbsp;&nbsp;~&nbsp;&nbsp;)<br>
&nbsp;`-.__.-~~-.__.-~~-.__.--'<br>
&nbsp;|&nbsp;&nbsp;*&nbsp;&nbsp;.&nbsp;&nbsp;*&nbsp;&nbsp;.&nbsp;&nbsp;*&nbsp;&nbsp;.&nbsp;&nbsp;*&nbsp;&nbsp;|<br>
&nbsp;|=======================|<br>
&nbsp;|&nbsp;&nbsp;.&nbsp;&nbsp;*&nbsp;&nbsp;.&nbsp;&nbsp;*&nbsp;&nbsp;.&nbsp;&nbsp;*&nbsp;&nbsp;.&nbsp;&nbsp;|<br>
&nbsp;|_______________________|
</samp></h5>

# fpga-lisp

**Автор · Author:** [AHAPXICT](https://github.com/juv4uk)

**Виправлення історичної атрибуції інструментів:** [заява власника](docs/AUTHORSHIP-ATTRIBUTION-CORRECTION-2026-12-23.md).

**A Lisp machine built in hardware, from a tagged word up · Lisp-машина, побудована в залізі — від таговоного слова вгору · Eine Lisp-Maschine, in Hardware gebaut — vom getaggten Wort an aufwärts**

[English](#english) · [Українська](#українська) · [Deutsch](#deutsch)

## English

`fpga-lisp` is a from-scratch Lisp machine implemented in SystemVerilog for the Sipeed Tang Primer 25K FPGA board (Gowin GW5A-25A). It is not a soft-core CPU running a Lisp interpreter — `CONS`/`CAR`/`CDR`/`ATOM`/`EQ` are physical hardware operations, and the machine grows upward from there toward its own `eval`, the same way [`my-lisp`](https://github.com/juv4uk/my-lisp) grows its standard library from seven primitives. `fpga-lisp` is the second of two committed implementations of the `my-lisp` language — a from-scratch HDL Lisp-machine core, developed in parallel with the reference Rust implementation (the semantic oracle), and eventually accountable to the same [implementation-independent conformance contract](docs/reference/conformance.my).

The full design philosophy, instruction set, memory model, and milestone-by-milestone roadmap live in [`docs/lisp-machine-plan.md`](docs/lisp-machine-plan.md) — read that first. The one-page constitution is [`docs/lisp-machine.md`](docs/lisp-machine.md).

### Proven on the real board

`(eval '(car (cons 'a 'b)) env) => a` ran on the physical Tang Primer 25K and was read back through `monitor.py`, not only in simulation: [record](docs/lisp-machine-plan.md). Bringing it up exposed and fixed three faults that simulation had hidden, among them the missing timing constraint (now `Fmax = 64.6 MHz` against the 50 MHz clock).

### Quick facts

- **Word**: 32 bits — 4-bit tag + 28-bit value. Tags: `FIXNUM`, `CONS`, `SYMBOL`, `NIL`, `TRUE`, `PRIMITIVE` — all 16 tag slots not yet used, 6 of 16 occupied.
- **Heap**: a bump-allocated cons-cell store (parallel `CAR`/`CDR` BRAMs), no garbage collector yet — but the design for one is already fixed: trace-based (mark-and-sweep), never reference counting, since `SETCDR`-built `letrec` closures can form real reference cycles.
- **ISA**: version 1.4 (`isa-contract.my`), 16 opcodes, all allocated. `CALL`/`RET`, `GETTAG`/`MAKEPRIM`/`GETVAL`, and `SETCDR` reuse the `JMP`/`MOV`/`ATOM` opcodes (RISC-V JAL/JALR-style dual-purposing) rather than consuming new instruction slots. `JF` matches my-lisp's truth semantics exactly: only the hardware `NIL` tag (encoding empty list `()`) is falsy; fixnum `0` is truthy (`NIL` is an implementation tag for `()`, not an independent language value).
- **Program memory**: 4096 words (12-bit PC), sized against the board's real BRAM budget (56 blocks on the GW5A-25A; the heap alone uses 16) rather than picked arbitrarily. The UART bootloader protocol length prefix is 2 bytes, little-endian.
- **Toolchain**: [`assembler.my`](assembler.my) (preferred self-hosted my-lisp asm → `.bin`, including per-program symbolic `LOADSYM` IDs from 900 and `.sym` sidecar), [`assembler.py`](assembler.py) (bootstrap/reference encoder), [`upload.py`](upload.py) (serial bootloader + terminal), [`monitor.py`](monitor.py) (post-`HALT` binary debug REPL: `reg <n>`, `heap <addr>`, `hp`).
- **Status**: a complete `eval(expr, env)` — atoms, `quote`, `cond`, closure application (1/2/N-ary), and primitive-procedure dispatch — plus real self-referential and mutually-recursive functions bootstrapped straight from `my-lisp`'s `lib/core.my`: `length`/`length-onto` (tail-recursive mutual pair), `reverse`/`reverse-onto`, `append`, and `equal?` (structural equality, not pointer comparison) all PASS in Icarus Verilog simulation, cross-checked against my-lisp's TCP semantic oracle. 34 milestones green at their documented evidence levels. See [`docs/testing.md`](docs/testing.md) for the full list and [`docs/lisp-machine-plan.md`](docs/lisp-machine-plan.md) for the detailed history. Tagged releases: `lisp-machine-v0.01`–`v0.04`.

### Build, simulate, flash

Simulate a testbench with [Icarus Verilog](http://iverilog.icarus.com/):

```bash
iverilog -g2012 -I fpga/rtl -o tb.vvp \
  fpga/rtl/lisp_word.sv fpga/rtl/heap.sv fpga/rtl/lisp_data_unit.sv \
  fpga/rtl/registers.sv fpga/rtl/instruction_decoder.sv fpga/rtl/control.sv \
  fpga/rtl/uart.sv fpga/rtl/bootloader.sv fpga/rtl/lisp_machine.sv \
  fpga/sim/tb_machine.sv
vvp tb.vvp
```

Synthesize and flash with the Gowin EDA toolchain (`gw_sh` + `programmer_cli`), targeting the GW5A-25A on the Tang Primer 25K:

```bash
gw_sh fpga/synth/build.tcl
programmer_cli --device GW5A-25A --operation_index 2 --fsFile impl/pnr/project.fs
```

Assemble and upload a program over UART:

```bash
my-lisp assembler.my your_program.asm your_program.bin
# fallback/reference: python assembler.py your_program.asm -o your_program.bin
python upload.py COM3 your_program.bin
python monitor.py COM3 your_program.bin   # upload + post-HALT debug REPL
```

### Resource usage (Gowin GW5A-25A)

Vendor P&R report numbers (`impl/pnr/project.rpt.txt`, recorded from a local implementation run) — NOTE: the report file itself is NOT committed to this repository; treat as recorded-until-committed:

| Resource | Total on device | Used | % |
|---|---|---|---|
| BSRAM (16 Kbit/block) | 56 | 24 (`imem`: 8, `heap`: 16) | 43% |
| DSP (27×18 multiplier) | 28 | 0 | 0% |
| LUT | 23,040 | ~1,363 | 6% |
| Register (FF) | 23,280 | ~952 | 5% |

Program memory (`imem`) and heap size were both chosen against this real BRAM budget, not picked arbitrarily — see [`docs/lisp-machine-plan.md`](docs/lisp-machine-plan.md) for the arithmetic. The 28 unused DSP blocks (each a 27×18 + 12×12 multiplier) are headroom for later work this core doesn't need yet: exact-rational arithmetic (numerator/denominator multiplication) and bignum limb multiplication both map naturally onto them instead of emulating multiplication in LUT logic.

### Repository layout

- [`fpga/rtl/`](fpga/rtl) — SystemVerilog source: word format, heap, data unit, register file, decoder, control unit, UART, bootloader, top-level integration.
- [`fpga/sim/`](fpga/sim) — one testbench per milestone (`tb_cons.sv`, `tb_atom_eq.sv`, `tb_list.sv`, `tb_control.sv`, `tb_call.sv`, `tb_env.sv`, `tb_lambda.sv`, `tb_eval_atom.sv`, `tb_monitor.sv`, `tb_machine.sv`).
- [`fpga/synth/`](fpga/synth) — Gowin synthesis script and pin constraints.
- [`docs/lisp-machine-plan.md`](docs/lisp-machine-plan.md) — the full roadmap and current status against it.
- [`isa-contract.my`](isa-contract.my) / [`docs/isa-contract.md`](docs/isa-contract.md) — the versioned machine-readable ISA boundary and its rationale.
- [`docs/testing.md`](docs/testing.md) — the milestone/testbench inventory.
- [`docs/reference/conformance.my`](docs/reference/conformance.my) — the implementation-independent contract from `my-lisp` that this core will eventually need to match.

## Українська

`fpga-lisp` — Lisp-машина, побудована з нуля на SystemVerilog для плати Sipeed Tang Primer 25K (Gowin GW5A-25A). Це не soft-core процесор, що виконує Lisp-інтерпретатор — `CONS`/`CAR`/`CDR`/`ATOM`/`EQ` є фізичними апаратними операціями, і машина росте вгору звідти до власного `eval`, так само як [`my-lisp`](https://github.com/juv4uk/my-lisp) вирощує свою стандартну бібліотеку із семи примітивів. `fpga-lisp` — друга з двох запланованих реалізацій мови `my-lisp`: HDL-ядро Lisp-машини з нуля, що розробляється паралельно з еталонною Rust-реалізацією (семантичним оракулом) і зрештою має відповідати тому самому [implementation-independent контракту сумісності](docs/reference/conformance.my).

Повна філософія дизайну, набір інструкцій, модель пам'яті та поетапний roadmap — у [`docs/lisp-machine-plan.md`](docs/lisp-machine-plan.md), читати першим. Однosторінкова "конституція" — [`docs/lisp-machine.md`](docs/lisp-machine.md).

### Доведено на справжній платі

`(eval '(car (cons 'a 'b)) env) => a` виконано на самій платі Tang Primer 25K і зчитано з неї через `monitor.py`, а не лише в симуляції: [запис](docs/lisp-machine-plan.md). Дорогою знайдено й виправлено три вади, яких симуляція не показувала, зокрема відсутнє обмеження часу (тепер `Fmax = 64,6 МГц` за потрібних 50 МГц).

### Коротко

- **Слово**: 32 біти — 4-бітний tag + 28-бітне значення. Теги: `FIXNUM`, `CONS`, `SYMBOL`, `NIL`, `TRUE`, `PRIMITIVE` — зайнято 6 з 16 можливих.
- **Heap**: сховище cons-комірок з bump-allocator (паралельні `CAR`/`CDR` BRAM), garbage collector'а поки немає — але його дизайн уже зафіксований: trace-based (mark-and-sweep), ніколи не reference counting, бо `letrec`-closures, побудовані через `SETCDR`, можуть утворювати справжні цикли посилань.
- **ISA**: версія 1.4 (`isa-contract.my`), 16 опкодів, усі зайняті. `CALL`/`RET`, `GETTAG`/`MAKEPRIM`/`GETVAL` і `SETCDR` перевикористовують опкоди `JMP`/`MOV`/`ATOM` (за принципом RISC-V JAL/JALR) замість нових слотів інструкцій. `JF` точно відповідає truth-семантиці my-lisp: лише апаратний тег `NIL` (що кодує порожній список `()`) є falsy; fixnum `0` є truthy (тег `NIL` є апаратною формою представлення `()`, а не окремою сутністю мови).
- **Пам'ять програми**: 4096 слів (12-бітний PC), розмір обраний під реальний BRAM-бюджет плати (56 блоків на GW5A-25A; сам heap займає 16), а не довільно. Префікс довжини протоколу UART-завантажувача — 2 байти little-endian.
- **Інструментарій**: [`assembler.my`](assembler.my) (переважний self-hosted my-lisp asm → `.bin`, символічні `LOADSYM` інтернуються per-program від ID 900 і дають `.sym` sidecar), [`assembler.py`](assembler.py) (bootstrap/reference), [`upload.py`](upload.py) (серійний завантажувач + термінал), [`monitor.py`](monitor.py) (бінарний debug REPL після `HALT`: `reg <n>`, `heap <addr>`, `hp`).
- **Стан**: повний `eval(expr, env)` — атоми, `quote`, `cond`, аплікація closure (1/2/N-арна) і диспетчеризація примітивних процедур — плюс справжні самореференційні й взаємно-рекурсивні функції, забутстраплені прямо з `my-lisp`'s `lib/core.my`: `length`/`length-onto` (хвостово-рекурсивна взаємна пара), `reverse`/`reverse-onto`, `append`, `equal?` (структурна рівність, не порівняння вказівників) — усі пройшли в симуляції Icarus Verilog, звірені проти TCP semantic oracle my-lisp. 34 milestone'и зелені на задокументованих рівнях доказів. Повний перелік — [`docs/testing.md`](docs/testing.md), детальна історія — [`docs/lisp-machine-plan.md`](docs/lisp-machine-plan.md). Теговані релізи: `lisp-machine-v0.01`–`v0.04`.

### Збірка, симуляція, прошивка

Симуляція тестбенчу через [Icarus Verilog](http://iverilog.icarus.com/):

```bash
iverilog -g2012 -I fpga/rtl -o tb.vvp \
  fpga/rtl/lisp_word.sv fpga/rtl/heap.sv fpga/rtl/lisp_data_unit.sv \
  fpga/rtl/registers.sv fpga/rtl/instruction_decoder.sv fpga/rtl/control.sv \
  fpga/rtl/uart.sv fpga/rtl/bootloader.sv fpga/rtl/lisp_machine.sv \
  fpga/sim/tb_machine.sv
vvp tb.vvp
```

Синтез і прошивка через Gowin EDA (`gw_sh` + `programmer_cli`), плата Tang Primer 25K (GW5A-25A):

```bash
gw_sh fpga/synth/build.tcl
programmer_cli --device GW5A-25A --operation_index 2 --fsFile impl/pnr/project.fs
```

Асемблювання й заливка програми через UART:

```bash
my-lisp assembler.my your_program.asm your_program.bin
# fallback/reference: python assembler.py your_program.asm -o your_program.bin
python upload.py COM3 your_program.bin
python monitor.py COM3 your_program.bin   # заливка + debug REPL після HALT
```

### Використання ресурсів (Gowin GW5A-25A)

Числа з vendor P&R звіту (`impl/pnr/project.rpt.txt`, записаного під час локальної реалізації) — УВАГА: сам файл звіту НЕ закомічено до цього репозиторію; рахувати як recorded-until-committed: оцінка:

| Ресурс | Всього на кристалі | Використано | % |
|---|---|---|---|
| BSRAM (16 Кбіт/блок) | 56 | 24 (`imem`: 8, `heap`: 16) | 43% |
| DSP (множник 27×18) | 28 | 0 | 0% |
| LUT | 23 040 | ~1 363 | 6% |
| Register (FF) | 23 280 | ~952 | 5% |

Розмір пам'яті програми (`imem`) і heap обрано саме під цей реальний BRAM-бюджет, а не довільно — розрахунок у [`docs/lisp-machine-plan.md`](docs/lisp-machine-plan.md). 28 невикористаних DSP-блоків (кожен — множник 27×18 + 12×12) — запас під те, що цьому ядру поки не потрібне: точна раціональна арифметика (множення чисельника/знаменника) і множення "лімбів" bignum природно лягають саме на них, а не на емуляцію множення через LUT-логіку.

### Структура репозиторію

- [`fpga/rtl/`](fpga/rtl) — SystemVerilog: формат слова, heap, data unit, регістровий файл, декодер, control unit, UART, bootloader, top-level.
- [`fpga/sim/`](fpga/sim) — по одному тестбенчу на milestone.
- [`fpga/synth/`](fpga/synth) — скрипт синтезу Gowin і pin-обмеження.
- [`docs/lisp-machine-plan.md`](docs/lisp-machine-plan.md) — повний roadmap і поточний стан.
- [`isa-contract.my`](isa-contract.my) / [`docs/isa-contract.md`](docs/isa-contract.md) — версіонована машинно-читана межа ISA та її обґрунтування.
- [`docs/testing.md`](docs/testing.md) — перелік milestone/тестбенчів.
- [`docs/reference/conformance.my`](docs/reference/conformance.my) — контракт сумісності з `my-lisp`.

## Deutsch

`fpga-lisp` ist eine von Grund auf in SystemVerilog gebaute Lisp-Maschine für das Sipeed-Tang-Primer-25K-FPGA-Board (Gowin GW5A-25A). Es ist kein Soft-Core-Prozessor, der einen Lisp-Interpreter ausführt — `CONS`/`CAR`/`CDR`/`ATOM`/`EQ` sind physische Hardware-Operationen, und die Maschine wächst von dort aus zu ihrem eigenen `eval`, genauso wie [`my-lisp`](https://github.com/juv4uk/my-lisp) seine Standardbibliothek aus sieben Primitiven heraus wachsen lässt. `fpga-lisp` ist die zweite von zwei geplanten Implementierungen der Sprache `my-lisp` — ein von Grund auf neuer HDL-Lisp-Maschinen-Kern, parallel zur kanonischen Rust-Implementierung entwickelt und letztlich demselben [implementierungsunabhängigen Konformitätsvertrag](docs/reference/conformance.my) verpflichtet.

Die vollständige Design-Philosophie, der Befehlssatz, das Speichermodell und die schrittweise Roadmap stehen in [`docs/lisp-machine-plan.md`](docs/lisp-machine-plan.md) — zuerst lesen. Die einseitige "Verfassung" ist [`docs/lisp-machine.md`](docs/lisp-machine.md).

### Auf dem echten Board bewiesen

`(eval '(car (cons 'a 'b)) env) => a` lief auf dem physischen Tang Primer 25K und wurde über `monitor.py` ausgelesen, nicht nur in der Simulation: [Protokoll](docs/lisp-machine-plan.md).

### Kurzfakten

- **Wort**: 32 Bit — 4-Bit-Tag + 28-Bit-Wert. Tags: `FIXNUM`, `CONS`, `SYMBOL`, `NIL`, `TRUE`, `PRIMITIVE` — 6 von 16 belegt.
- **Heap**: ein Bump-Allocator-Cons-Zellen-Speicher (parallele `CAR`/`CDR`-BRAMs), noch kein Garbage Collector — dessen Design steht aber bereits fest: trace-basiert (Mark-and-Sweep), niemals Reference Counting, da über `SETCDR` gebaute `letrec`-Closures echte Referenzzyklen bilden können.
- **ISA**: Version 1.4 (`isa-contract.my`), 16 Opcodes, alle belegt. `CALL`/`RET`, `GETTAG`/`MAKEPRIM`/`GETVAL` und `SETCDR` nutzen die Opcodes von `JMP`/`MOV`/`ATOM` wieder (RISC-V-JAL/JALR-Stil) statt neue Instruktions-Slots zu verbrauchen. `JF` entspricht exakt der Wahrheitssemantik von my-lisp: nur `NIL` ist falsy, Fixnum `0` ist truthy.
- **Programmspeicher**: 4096 Woerter (12-Bit-PC), dimensioniert nach dem realen BRAM-Budget des Boards (56 Bloecke auf dem GW5A-25A; der Heap allein nutzt 16). Das Laengenpraefix des UART-Bootloader-Protokolls ist 2 Byte, Little-Endian.
- **Toolchain**: [`assembler.my`](assembler.my) (bevorzugter self-hosted my-lisp-Assembler; symbolische `LOADSYM`-Operanden werden pro Programm ab ID 900 interniert und erzeugen eine `.sym`-Sidecar-Datei), [`assembler.py`](assembler.py) (Bootstrap/Referenz), [`upload.py`](upload.py), [`monitor.py`](monitor.py) (binäres Debug-REPL nach `HALT`).
- **Status**: ein vollständiges `eval(expr, env)` — Atome, `quote`, `cond`, Closure-Anwendung (1/2/N-är) und Dispatch primitiver Prozeduren — plus echte selbstreferenzielle und wechselseitig rekursive Funktionen, direkt aus `my-lisp`'s `lib/core.my` gebootstrapt: `length`/`length-onto` (schwanzrekursives Paar), `reverse`/`reverse-onto`, `append`, `equal?` (strukturelle statt Zeiger-Gleichheit) — alle in der Icarus-Verilog-Simulation bestanden, gegen my-lisps TCP-Orakel abgeglichen. 34 Meilensteine auf ihren dokumentierten Evidenzstufen grün. Vollständige Liste in [`docs/testing.md`](docs/testing.md), Details in [`docs/lisp-machine-plan.md`](docs/lisp-machine-plan.md). Getaggte Releases: `lisp-machine-v0.01`–`v0.04`.

### Bauen, Simulieren, Flashen

Testbench mit [Icarus Verilog](http://iverilog.icarus.com/) simulieren:

```bash
iverilog -g2012 -I fpga/rtl -o tb.vvp \
  fpga/rtl/lisp_word.sv fpga/rtl/heap.sv fpga/rtl/lisp_data_unit.sv \
  fpga/rtl/registers.sv fpga/rtl/instruction_decoder.sv fpga/rtl/control.sv \
  fpga/rtl/uart.sv fpga/rtl/bootloader.sv fpga/rtl/lisp_machine.sv \
  fpga/sim/tb_machine.sv
vvp tb.vvp
```

Synthese und Flashen über die Gowin-EDA-Toolchain (`gw_sh` + `programmer_cli`), Ziel GW5A-25A auf dem Tang Primer 25K:

```bash
gw_sh fpga/synth/build.tcl
programmer_cli --device GW5A-25A --operation_index 2 --fsFile impl/pnr/project.fs
```

Programm assemblieren und per UART hochladen:

```bash
my-lisp assembler.my your_program.asm your_program.bin
# Fallback/Referenz: python assembler.py your_program.asm -o your_program.bin
python upload.py COM3 your_program.bin
python monitor.py COM3 your_program.bin   # Upload + Debug-REPL nach HALT
```

### Ressourcennutzung (Gowin GW5A-25A)

Gemessen aus `impl/pnr/project.rpt.txt` nach dem aktuellen Build — keine Schätzung:

| Ressource | Gesamt auf dem Chip | Genutzt | % |
|---|---|---|---|
| BSRAM (16 Kbit/Block) | 56 | 24 (`imem`: 8, `heap`: 16) | 43% |
| DSP (27×18-Multiplizierer) | 28 | 0 | 0% |
| LUT | 23.040 | ~1.363 | 6% |
| Register (FF) | 23.280 | ~952 | 5% |

Programmspeicher (`imem`) und Heap-Groesse wurden nach diesem realen BRAM-Budget gewaehlt, nicht willkuerlich — Rechnung in [`docs/lisp-machine-plan.md`](docs/lisp-machine-plan.md). Die 28 ungenutzten DSP-Bloecke sind Reserve fuer spaetere Arbeit: exakte rationale Arithmetik und Bignum-Multiplikation passen natuerlich darauf, statt Multiplikation in LUT-Logik zu emulieren.

### Repository-Struktur

- [`fpga/rtl/`](fpga/rtl) — SystemVerilog-Quellcode.
- [`fpga/sim/`](fpga/sim) — eine Testbench pro Meilenstein.
- [`fpga/synth/`](fpga/synth) — Gowin-Syntheseskript und Pin-Constraints.
- [`docs/lisp-machine-plan.md`](docs/lisp-machine-plan.md) — vollständige Roadmap und aktueller Status.
- [`isa-contract.my`](isa-contract.my) / [`docs/isa-contract.md`](docs/isa-contract.md) — die versionierte maschinenlesbare ISA-Grenze und ihre Begründung.
- [`docs/testing.md`](docs/testing.md) — Meilenstein-/Testbench-Inventar.
- [`docs/reference/conformance.my`](docs/reference/conformance.my) — Konformitätsvertrag mit `my-lisp`.

## Архівний UPC-8 приклад: джерело карти контактів

Файл [`tang_primer_25k.cst`](evidence/upc8-demo/owner-reference-2026-09-06/tang_primer_25k.cst) збережено в архіві, наданому власником 6 вересня 2026 року (коміт [`fc62bfac`](https://github.com/juv4uk/fpga-lisp/commit/fc62bfacde86da91be47e59955e582eb1cbd769e)). Його заголовок вказує на Sipeed examples і community issue #11. Карта контактів `pmod_io[0..12]` збігається з відповідними призначеннями в [Sipeed `pmod_led.cst`](https://github.com/sipeed/TangPrimer-25K-example/blob/434ef838e20836d6cc7e07b1dd1994d0de4a74e2/pmod_led/src/pmod_led.cst); у нашому файлі ці контакти прив'язані до власних сигналів UPC-8, а для кнопок задано `PULL_MODE=DOWN`.

[Issue #11](https://github.com/sipeed/TangPrimer-25K-example/issues/11) — це повідомлення про хибне призначення контакту кнопки та відсутнє підтягування вниз; окремий [PR #16](https://github.com/sipeed/TangPrimer-25K-example/pull/16) має назву *Update CST of PMOD-LED*. Тому issue #11 не слід називати готовим виправленням Sipeed.

У перевіреному upstream-репозиторії Sipeed GitHub не визначає ліцензію, а кореневого `LICENSE` не знайдено. Цей факт не встановлює дозволу на копіювання чи поширення інших файлів Sipeed. Кореневий LICENSE цього репозиторію не змінює умов сторонніх матеріалів; не приписуй upstream-прикладам ВОЛЬНОСТІ й не роби висновків про дозвіл, якого не задокументовано.

## Ліцензія · ВОЛЬНОСТІ

Канонічний текст у [LICENSE](LICENSE) — п'ять речень ВОЛЬНОСТЕЙ. Він визначає принцип вільного користування, вивчення, зміни й творення нового, пам'ятання про волю іншого, недопущення влади над наступниками та прагнення залишати більше можливостей і менше залежності.

**Авторська робота власника — під ВОЛЬНОСТЯМИ; чужа робота — під її власною ліцензією.** Upstream, форки, дзеркала, імпортовані дерева, бібліотеки, залежності, сторонні тексти, дані, моделі й медіа зберігають свої LICENSE, COPYING, NOTICE, SPDX, copyright та атрибуцію. Сам факт розміщення в нашому репозиторії не змінює походження.

Переваги ВОЛЬНОСТЕЙ — людяний короткий текст, низький поріг розуміння, зрозуміла свобода досліджувати й творити, взаємність, рівність автора й отримувача перед принципом та орієнтир на свободу наступників без залежності. Усе сказано в самому LICENSE; не приписуйте йому положень, яких у ньому немає.

Повна політика для агентів про авторську роботу власника й чужі твори: [LICENSING-POLICY.md](https://github.com/juv4uk/pravda/blob/master/docs/LICENSING-POLICY.md).


## Ліцензія та походження

**Авторство.** Авторська робота в цьому репозиторії є виключно роботою AHAPXICT. Автор не дозволяє применшувати його внесок у розвиток наук і технологій або приписувати його роботу машині чи іншій людині.

**Authorship.** The authored work in this repository is solely the work of AHAPXICT. The author does not permit belittling this contribution to science and technology, or attributing the work to a machine or to another person.

**Машини не є суб'єктами авторства.** AI-модель, агент або програмний інструмент не має суб'єктності й не може бути автором чи співавтором. Його назва в історичному Git trailer `Co-authored-by` не створює авторства, частки авторства або прав на твір. Авторська робота власника — робота AHAPXICT; інструменти є лише засобами її створення.

Оригінальний авторський внесок цього репозиторію, на який автор має права, — під **ВОЛЬНОСТЯМИ** ([LICENSE](LICENSE)). Сторонні роботи, upstream-код, форки, vendor, submodule, бібліотеки, залежності, дані, моделі, ваги та медіа залишаються під власними ліцензіями, attribution і NOTICE. Кореневий LICENSE не перелицензовує автоматично все дерево.

Переваги ВОЛЬНОСТЕЙ: вільне користування, вивчення, зміна й творення нового; взаємність волі; симетрія автора й користувача; відмова від панування над наступником; більше можливостей і менше залежності; короткий зрозумілий текст. Усе сказано в самому LICENSE.

Не називай ВОЛЬНОСТІ MIT/GPL/Apache, copyleft, public domain, OSI-approved або стандартним SPDX ID. Не домислюй патентний grant, warranties, liability, termination, sublicensing, source disclosure, share-alike чи галузеві заборони. Не переносити archived VEPL/HFL-чернетки в чинні умови. Не змінюй LICENSE без прямого рішення власника.



Повні правила для агентів і provenance: [політика ВОЛЬНОСТЕЙ](https://github.com/juv4uk/pravda/blob/master/docs/LICENSING-POLICY.md).

Власник відкликав машинну атрибуцію, зафіксовану в історичних трейлерах. Самі старі повідомлення комітів поки не переписані; підтверджені записи наведено в [заяві власника для цього репозиторію](docs/AUTHORSHIP-ATTRIBUTION-CORRECTION-2026-12-23.md) та [центральному реєстрі](https://github.com/juv4uk/pravda/blob/master/docs/AUTHORSHIP-CORRECTIONS-2026-12-23.md).
