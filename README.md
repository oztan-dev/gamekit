# OZTAN GameKit

Find the step where an interrupted save pays a reward twice. Run the same scenario in the Godot editor and on a headless test machine. GameKit runs locally, with synthetic data and no store credentials.

**1.0.0 · Godot 4.8 · GDScript · MIT** · [Türkçe](#türkçe) · [Economy lab](docs/Lab.md) · [Changes](CHANGELOG.md)

[Download the plugin](https://github.com/oztan-dev/gamekit/releases/download/v1.0.0/oztan-gamekit-1.0.0.zip) · [Run your first project test](docs/First-test.md) · [Check CI results](https://github.com/oztan-dev/gamekit/actions/workflows/verify.yml)

**Try it without Godot.** [Download the offline demo](https://github.com/oztan-dev/gamekit/raw/refs/heads/main/docs/GameKit-Demo.html) and open the HTML file in your browser. Jump to step 3 and switch from **Faulty save** to **Safe save**. The extra 20 coins disappear. The replay uses recorded Godot outputs. The economy tab runs a JavaScript simulation locally.

[Report a mismatch](https://github.com/oztan-dev/gamekit/issues/new) with the step or the price, seed and duration, plus the expected and observed result. Use synthetic examples and leave out private saves and credentials.

**What happens if a reward arrives twice?** In the [one-file example](examples/first_provider.gd), a wallet starts with 80 coins. Each notification carries 20 coins.

| Receipt sequence | A | A again | B | A again after B |
| --- | ---: | ---: | ---: | ---: |
| Balance | 100 | 100 | 120 | 120 |

A new receipt for the same amount should pay out. An old receipt should stay paid even after a different reward. The [walkthrough](docs/First-test.md) shows how to reproduce a failure and connect your own wallet.

## Try a double payment

![Case 01 shows the first duplicate at step 3, with 120 coins instead of 100](docs/media/GameKit-replay.png)

1. Import this repository's project.godot. Open **OZTAN GameKit** in the bottom panel. Enable the plugin in Project Settings if necessary.
2. Run all 20 cases. Choose **01**, enable fault injection and run the selected case. Step 3 shows **100 expected, 120 actual**. Saving the balance without its delivery record lets a retry pay twice. Disable the fault and rerun.
3. Press F5 to play **Lantern Post**. Pack three letters and send the boat. Interrupt the payout, reload and repeat the receipt. A single delivery should take you from 80 to 100 coins and stay there. The scene saves to user://lantern_post/. The four D-series scenarios use memory instead.

## Install in a project

Copy only `addons/oztan_gamekit` to the same path under your project root, or extract the plugin ZIP there. Enable it under Project Settings → Plugins. The 16 built-ins test a reference model. To exercise your own code, point project.godot at a reviewed local script as in this repository.

~~~ini
[oztan_gamekit]
provider="res://demo/provider.gd"
~~~

Use [the provider](demo/provider.gd) and [its adapter](demo/post.gd) as examples. Replace the path with your script. The provider is an @tool RefCounted with a zero-argument constructor. Its catalog() returns up to 256 unique scenarios. Each needs a string id and title and a steps array. Each step holds a label, an event dictionary and expected integer or boolean metrics. Use short IDs like D01, distinct from built-ins and _provider_error.

create_adapter(id) returns a fresh RefCounted with reset(faulty) and apply_event(event). The latter returns observed metrics synchronously. Only expected fields are compared. Use isolated fixtures, never live accounts. Providers execute with local editor permissions. See [security](SECURITY.md) and [standalone example](examples/stamps.gd).

## Reproduce from the terminal

~~~sh
cli=res://addons/oztan_gamekit/cli.gd
godot --headless -s "$cli" > results.log
python3 tools/report.py results.log results.html
godot --headless -s "$cli" -- --case=D02 --repeat=100
godot --headless -s "$cli" -- --matrix --case=L013
godot --headless -s "$cli" -- --compare --seed=42 --days=5 --price=125
# Intentional failure, exit 1
godot --headless -s "$cli" -- --case=01 --faulty
~~~

Exit 0 means success, 1 a scenario failure and 2 invalid input. The scenario CLI prints one JSON summary after the engine banner. The offline HTML tool reads that summary, including failed cases. A selected editor report is a single case. Use --builtin to ignore the provider, --matrix for all 144 synthetic recovery sequences or --simulate for a single economy run. See [snapshot comparison and limitations](docs/Lab.md).

## Verify and package

Use Python 3.10+ and Godot 4.8 on PATH, or set GODOT to the executable's absolute path.

~~~sh
python3 tests/verify.py
python3 tools/package.py
~~~

The verification suite starts and stops its own Godot child processes. It checks the panel, 67 contracts, five mutations, recovery across restarts, the demo, deterministic replay, escaped HTML and a clean plugin installation. Packaging writes a ZIP and SHA-256 file under dist/. The ZIP contains the plugin and license only. Exclude development tools from production exports.

## Türkçe

**Godot kurmadan dene.** [Çevrimdışı demoyu indir](https://github.com/oztan-dev/gamekit/raw/refs/heads/main/docs/GameKit-Demo.html) ve HTML dosyasını tarayıcıda aç. Üçüncü adımda güvenli kayda geçince fazla 20 altının kaybolduğunu görebilirsin. Ödül testi Godot kayıtlarını kullanır. Ekonomi simülasyonu tarayıcıda çalışır.

Kendi projenizde denemek için [eklenti ZIP’ini](https://github.com/oztan-dev/gamekit/releases/download/v1.0.0/oztan-gamekit-1.0.0.zip) indirin ve [tek dosyalık W01 örneğini](docs/First-test.md) çalıştırın. A, A, B, A sırasıyla gelen dört bildirim iki ayrı ödül vermeli.

Depodaki demoyu denemek için Godot 4.8 ile projeyi açıp alt panelden **OZTAN GameKit** sekmesine girin. Tümünü çalıştırınca 16 yerleşik senaryo ve 4 demo senaryosu görünür. 01’i seçip hata ekleyin. Üçüncü adımda bakiye 100 yerine 120 olur. Hata filtresinden sonucu inceleyin. F5 ile örnek oyunda aynı ödülü yeniden talep etmeyi deneyin.

Kendi oyununuzda yalnızca eklenti klasörünü kopyalayın. Oyun kodunuzu sınamak için yukarıdaki provider ayarını kendi test betiğinize yönlendirin. Gerçek oyuncu kayıtları yerine geçici veri kullanın.
