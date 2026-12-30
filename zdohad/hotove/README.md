# Готові файли для плати

Плата Sipeed Tang Primer 25K. Щоб записати, нічого складати не треба, досить програматора Gowin.

| Файл | Що це | Складено з | Перевірено на платі |
|---|---|---|---|
| `oko-nebo.fs` | око Здогаду з пам'яттю неба, схему писано руками | `zdohad/nebo` | так, числа ті самі, що й в Anu |
| `oko-anu-nebo.fs` | те саме, але око складено з програми на Anu; **воно зараз у постійній пам'яті плати** | `zdohad/oko-anu` | так, числа ті самі, що й в Anu |
| `zubchatky.fs` | конвеєр із `gears.anu`, одна робота для процесора, карти й плати; лише в тимчасову пам'ять | `zdohad/z-anu` | так, усі 4 294 967 296 запитань розподілено на трьох, вибіркові шматки збіглися |
| `droby.fs` | множення точних дробів щотакту, з `fraction.anu`; лише в тимчасову пам'ять | `zdohad/z-anu` | так, 67 млн добутків ті самі, що на процесорі |
| `droby-suma.fs` | додавання точних дробів щотакту, з `fraction-sum.anu`; лише в тимчасову пам'ять | `zdohad/z-anu` | так, 67 млн сум ті самі, що на процесорі |
| `lisp-mashyna.fs` | лісп-машина, стерта з плати 30.12.2026 | `fpga/synth/build.tcl` | ще ні, лише складено: 58 МГц за межі 50 |

Назавжди, у постійну пам'ять:

```text
programmer_cli.exe --cable-index 4 --location 449 --device GW5A-25A --operation_index 54 --frequency 2.5MHz --fsFile oko-anu-nebo.fs
```

Що саме завантажилося, каже `--operation_index 0`: User Code `0000FB2F` це `oko-anu-nebo.fs`, `00004F0C` це `oko-nebo.fs`.

Спробувати до вимкнення струму: `--operation_index 2` без `--frequency`. Стерти: `--operation_index 52`.

SHA-256:

```text
02748ec4b82211e5563215d6a2483cded3023255a1c8dc1f4618b0f981c2079c  oko-nebo.fs
f2f3ca62215b1373409eaaa905e547c216f20320a85599012686c840c1f4fbf4  oko-anu-nebo.fs
f828ef64e549cb625c6d1bcff99bd7cd4fe1fb806286353c20a1e4c47a7a6090  lisp-mashyna.fs
089decf52b55466e138c2b60902d1122117d7c77101f87de6c4166527210df9e  droby.fs
3bfc586b6803622f3c6b5af7602b5842631cfc514e6768fca8b8e22ea8cc9bfd  droby-suma.fs
eb92246f4f642c8409cc0b063d7f7eef549326729430e08079f95726fa2d7174  zubchatky.fs
```

Файли зроблено засобом Gowin V1.9.12.04. Небо в плату присилає `slaty.rs` з теки `zdohad/nebo`.
