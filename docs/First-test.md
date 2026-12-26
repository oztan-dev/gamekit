# Test a reward in your own Godot project

Start with a new, disposable Godot 4.8 project. This example keeps everything in memory. It uses the released plugin and one script. No demo assets, Python or store account are needed.

## Install

1. Extract [the v1.0.0 plugin ZIP](https://github.com/oztan-dev/gamekit/releases/download/v1.0.0/oztan-gamekit-1.0.0.zip) beside project.godot. Check that `addons/oztan_gamekit/plugin.cfg` exists.
2. Review [first_provider.gd](../examples/first_provider.gd) and save the [raw script](https://raw.githubusercontent.com/oztan-dev/gamekit/main/examples/first_provider.gd) beside project.godot. Use the filename `first_provider.gd`. Only run trusted scripts in the editor.
3. With the editor closed, add this section to project.godot. If the section exists, add the provider key there. Keep a copy of any previous setting.

~~~ini
[oztan_gamekit]
provider="res://first_provider.gd"
~~~

Open the project, enable OZTAN GameKit under Project Settings → Plugins and open the bottom panel. Select **W01** and run it. Alternatively, run this from the project root with Godot on your PATH.

~~~sh
godot --headless -s res://addons/oztan_gamekit/cli.gd -- --case=W01
~~~

## Read the result

The wallet starts at 80. Every notification promises 20 coins. Only a new receipt should change the balance.

| Step | Event | Balance | Unique receipts | What it checks |
| --- | --- | ---: | ---: | --- |
| 1 | Pay A | 100 | 1 | First delivery |
| 2 | Retry A | 100 | 1 | Duplicate notification |
| 3 | Pay B | 120 | 2 | Equal amounts can be separate rewards |
| 4 | Retry A after B | 120 | 2 | Remembering only the last receipt misses older retries |

The command returns 0. To see a failure, change `if receipts.has(receipt):` to `if false:` in the example wallet and rerun the command. It returns 1. The first mismatch is step 2, with 120 coins instead of 100. Restore the original line before continuing.

## Connect your code

Replace the example Wallet with an isolated instance of your reward service. In reset(), create a fresh fixture with 80 coins. In apply_event(), deliver the receipt through your normal code and return the observed balance and receipt count. Keep the expected values independent of that code.

W01 tests retries within a single session. For recovery across restarts, see [the demo provider](../demo/provider.gd). If W01 is missing, check the script path and rerun without --builtin. To remove the example, remove the provider setting and the copied script.

[Report a reproducible problem](https://github.com/oztan-dev/gamekit/issues/new?template=bug.md) with the engine version and first differing step. Use fake receipt IDs and omit player data.
