@tool
extends RefCounted
## Independent synthetic experiments. No disk, clock, engine RNG or network.

const DEFAULTS := {"initial": 80, "income": 30, "variance": 10, "price": 100}
const MODULUS := 2147483647
const MAX_DAYS := 3650


static func simulate(seed_value: int = 42, days: int = 30, config: Dictionary = {}) -> Dictionary:
	if seed_value < 1 or seed_value >= MODULUS:
		return {"error": "invalid_seed"}
	if days < 1 or days > MAX_DAYS:
		return {"error": "invalid_days"}
	var rules := DEFAULTS.duplicate()
	for key in config:
		var value: Variant = config[key]
		if not rules.has(key) or not value is int or value < 0 or value > 1000000:
			return {"error": "invalid_config"}
		rules[key] = value
	if rules.price == 0 or rules.variance > rules.income:
		return {"error": "invalid_config"}

	var balance: int = rules.initial
	var price: int = rules.price
	var variance: int = rules.variance
	var earned := 0
	var items := 0
	var first := 0
	var wait := 0
	var longest := 0
	var low := balance
	var stream := seed_value
	var daily := []
	for day in range(1, days + 1):
		# One Park-Miller draw per day, even if variance is zero.
		stream = (stream * 48271) % MODULUS
		var income: int = rules.income + stream % (2 * variance + 1) - variance
		earned += income
		balance += income
		var purchased := balance >= price
		if purchased:
			balance -= price
			items += 1
			if first == 0:
				first = day
			wait = 0
		else:
			wait += 1
			longest = maxi(wait, longest)
		low = mini(low, balance)
		daily.append({"day": day, "income": income, "purchased": purchased,
			"balance": balance, "items": items})
	return {"error": "", "seed": seed_value, "days": days, "config": rules,
		"daily": daily, "summary": {"balance": balance, "earned": earned,
		"spent": items * price, "items": items, "first_purchase_day": first,
		"blocked_days": days - items, "min_balance": low, "max_wait_days": longest}}


static func compare(seed_value: int = 42, days: int = 30, baseline: Dictionary = {},
		candidate: Dictionary = {"price": 125}) -> Dictionary:
	var left := simulate(seed_value, days, baseline)
	if left.error != "":
		return left
	var right := simulate(seed_value, days, candidate)
	if right.error != "":
		return right
	var first := 0
	for i in days:
		if left.daily[i] != right.daily[i]:
			first = i + 1
			break
	var differences := diff(left, right)
	return {"error": "", "seed": seed_value, "days": days,
		"baseline": left, "candidate": right, "differences": differences,
		"changed": not differences.is_empty(), "first_changed_day": first}


## Trusted, acyclic, JSON-shaped public snapshots only. No redaction.
static func diff(before: Dictionary, after: Dictionary) -> Array:
	var changes := []
	_compare_at(before, after, "", changes)
	return changes


static func _compare_at(a: Variant, b: Variant, path: String, changes: Array) -> void:
	if a is Dictionary and b is Dictionary:
		var keys: Array = a.keys()
		for key in b:
			if not a.has(key):
				keys.append(key)
		keys.sort()
		for key in keys:
			var token := str(key).replace("~", "~0").replace("/", "~1")
			_child(a, b, key, a.has(key), b.has(key), path + "/" + token, changes)
	elif a is Array and b is Array:
		for i in maxi(a.size(), b.size()):
			_child(a, b, i, i < a.size(), i < b.size(), path + "/" + str(i), changes)
	elif typeof(a) != typeof(b) or a != b:
		changes.append({"path": path, "kind": "changed", "before": a, "after": b})


static func _child(a: Variant, b: Variant, key: Variant, exists_a: bool, exists_b: bool,
		path: String, changes: Array) -> void:
	if exists_a and exists_b:
		_compare_at(a[key], b[key], path, changes)
	else:
		changes.append({"path": path, "kind": "removed" if exists_a else "added",
			"before": a[key] if exists_a else null, "after": b[key] if exists_b else null})


static func catalog() -> Array:
	var scenarios := []
	for origin in ["fresh", "empty", "migrated"]:
		for cut in ["normal", "torn", "resaved", "live"]:
			for repeat_kind in ["same", "conflict", "different"]:
				for purchase in ["cheap", "exact", "abort", "over"]:
					var id := "L%03d" % (scenarios.size() + 1)
					var title := "%s / %s / %s / %s" % [origin, cut, repeat_kind, purchase]
					scenarios.append({"id": id, "title": title,
						"steps": _sequence(origin, cut, repeat_kind, purchase)})
	return scenarios


static func _step(label: String, event: Dictionary, expected: Dictionary) -> Dictionary:
	return {"label": label, "event": event, "expected": expected.duplicate()}


## Closed-form fixtures for the demo. No calls to the adapter when building expectations.
static func _sequence(origin: String, cut: String, repeat_kind: String, purchase: String) -> Array:
	var steps := []
	var expected := {"balance": 80, "items": 0, "deliveries": 0, "schema": 2, "conflicts": 0}
	if origin == "empty":
		expected.balance = 0
		steps.append(_step("Start empty", {"type": "empty"}, expected))
	elif origin == "migrated":
		expected.merge({"items": 1, "deliveries": 1, "schema": 1}, true)
		steps.append(_step("Load v1", {"type": "legacy"}, expected))
		expected.schema = 2
		steps.append(_step("Upgrade to v2", {"type": "migrate"}, expected))
		steps.append(_step("Redeliver legacy key", {"type": "reward", "id": "old", "amount": 20}, expected))

	expected.balance = 20 if origin == "empty" else 100
	expected.deliveries = 2 if origin == "migrated" else 1
	steps.append(_step("Deliver A", {"type": "reward", "id": "A",
		"amount": 20, "interrupt": cut != "normal"}, expected))
	if cut == "resaved":
		steps.append(_step("Resave live state", {"type": "save"}, expected))
	if cut != "live":
		steps.append(_step("Restart before replay", {"type": "restart"}, expected))

	var replay := {"type": "reward", "id": "A", "amount": 20}
	if repeat_kind == "conflict":
		replay.amount = 50
		expected.conflicts = 1
	elif repeat_kind == "different":
		replay.id = "B"
		expected.balance += 20
		expected.deliveries += 1
	steps.append(_step("Replay or alternative", replay, expected))
	# A new key can temporarily hide a missing receipt. Probe A again in all cases.
	steps.append(_step("Probe A", {"type": "reward", "id": "A", "amount": 20}, expected))

	var price: int = expected.balance
	match purchase:
		"cheap":
			price = 1
			expected.balance -= 1
			expected.items += 1
		"exact":
			expected.balance = 0
			expected.items += 1
		"over":
			price += 1
	steps.append(_step("Attempt purchase", {"type": "buy", "price": price,
		"cut": "before" if purchase == "abort" else "after"}, expected))
	steps.append(_step("Check durable balance", {"type": "restart"}, expected))
	return steps
