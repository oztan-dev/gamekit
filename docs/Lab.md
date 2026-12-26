# Economy lab and recovery matrix

Run these from the directory containing `project.godot`. The examples use synthetic data and require no store account, save slot, or network access.

```sh
godot --headless -s res://addons/oztan_gamekit/cli.gd -- --simulate --days=5 --seed=42
godot --headless -s res://addons/oztan_gamekit/cli.gd -- --compare --days=5 --seed=42 --price=125
godot --headless -s res://addons/oztan_gamekit/cli.gd -- --matrix
godot --headless -s res://addons/oztan_gamekit/cli.gd -- --matrix --case=L013
godot --headless -s res://tests/lab.gd
```

## Reading a price change

![At seed 42 the shopper buys on days 1 and 4 at 100 coins, but only on day 2 at 125 coins](media/GameKit-economy.png)

At seed 42, the first five deposits are 20, 38, 37, 25 and 22. Both versions start with 80 coins. Each day the shopper deposits the income, then buys at most one item if affordable.

| Price | Purchases by day | Earned | Spent | Closing balance | Longest wait |
| --- | --- | ---: | ---: | ---: | ---: |
| 100 | 1, 4 | 142 | 200 | 22 | 2 days |
| 125 | 2 | 142 | 125 | 97 | 3 days |

The more expensive version leaves the player with 75 more coins and one fewer item. The first difference appears on day 1. Inspect `/daily/0/purchased` and `/daily/0/balance` to identify the cause. The lab models one buying policy. It does not estimate revenue, engagement or retention.

## API

```gdscript
const Lab = preload("res://addons/oztan_gamekit/core/lab.gd")

func inspect_prices() -> Dictionary:
    var original := {"initial": 80, "income": 30, "variance": 10, "price": 100}
    var revised := original.duplicate()
    revised.price = 125
    return Lab.compare(42, 5, original, revised)
```

- `Lab.simulate(seed_value, days, config)` returns the resolved configuration, daily history and summary. The default seed is 42 and the default duration is 30 days.
- `Lab.compare(seed_value, days, baseline, candidate)` runs the same series of random draws twice. Both configurations override the defaults independently. The default candidate changes only the price to 125. A successful report includes both runs, `differences`, `changed` and `first_changed_day`. A configuration change can leave the observed days identical. In that case `changed` is true and `first_changed_day` is zero.
- Check `error` before accessing results. An empty string means success. Failures return `invalid_seed`, `invalid_days` or `invalid_config`.
- `Lab.diff(before, after)` compares two trusted, acyclic snapshots with string dictionary keys, arrays and JSON scalar values. It returns deterministic JSON Pointer paths with `added`, `removed` or `changed` and both values. The kind distinguishes missing keys from explicit nulls. Integers and floats are distinct. Compare the same representation on both sides. Arrays use zero-based indices. A new or deleted subtree is one difference. **Supply only public metrics.** The diff includes values without filtering and may retain references to nested containers.

Seeds range from 1 through 2,147,483,646. Days range from 1 through 3,650. The four configuration values in the example show the defaults. They must be integers from 0 through 1,000,000. Price must be positive and variance cannot exceed income. Each day updates the seed by multiplying by 48,271 modulo 2,147,483,647. The daily deposit equals income minus variance plus the new seed modulo twice the variance plus one. One draw is consumed even at zero variance.

`min_balance` includes the initial balance and daily closing balances. `blocked_days` counts days without a purchase. `max_wait_days` measures the longest such streak, including an unfinished wait at the end. `first_purchase_day` starts at one and stays zero if no purchase occurs.

## Fault matrix

`Lab.catalog()` creates 144 independent Runner specifications, L001 through L144. They are opt-in and target the demo adapter. IDs follow these dimensions in order, with the purchase changing fastest.

| Dimension | Cases |
| --- | --- |
| Starting state | Fresh wallet, empty wallet, migrated v1 with a previously delivered reward |
| Reward persistence | Normal restart, torn checkpoint and restart, explicit resave before restart, uninterrupted live replay |
| Next notification | Same key and amount, same key with conflicting amount, distinct key with equal amount |
| Purchase | One coin, exact balance, interrupted before commit, one coin above balance |

The expected balances, item counts, delivery counts, schema and conflict counters are derived directly from the scenario. The generator never consults the adapter. Replaying A after B can expose a missing receipt that accepting B alone would hide. The last restart checks persistence of the purchase result.

Run `tests/lab.gd` to exercise both the reference and the deliberately faulty adapter. All 144 reference runs must pass. With the fault enabled, exactly 36 torn-checkpoint scenarios should expose a duplicate and the other 108 should still pass. These are in-memory checkpoints. Use the separate process-restart experiment for file replacement behavior. Neither experiment attests to a physical device surviving power loss.
