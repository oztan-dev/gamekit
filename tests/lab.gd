extends SceneTree

const Lab = preload("res://addons/oztan_gamekit/core/lab.gd")
const Runner = preload("res://addons/oztan_gamekit/core/runner.gd")
const Adapter = preload("res://addons/oztan_gamekit/core/demo_adapter.gd")
var failures := 0


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL " + label)


func _initialize() -> void:
	_matrix()
	_simulation()
	_versions()
	print("Lab failures: ", failures)
	quit(1 if failures else 0)


func _matrix() -> void:
	var ids := {}
	var sequences := {}
	var detected := 0
	var specs := Lab.catalog()
	_check(specs.size() == 144 and specs == Lab.catalog(), "stable product")
	for spec: Dictionary in specs:
		_check(spec.id.begins_with("L") and not ids.has(spec.id), spec.id + " unique ID")
		ids[spec.id] = true
		var events := []
		for step: Dictionary in spec.steps:
			events.append(step.event)
		var fingerprint := JSON.stringify(events)
		_check(not sequences.has(fingerprint), spec.id + " unique event stream")
		sequences[fingerprint] = true
		var clean := Runner.run(spec, Adapter.new())
		_check(clean.passed and clean.steps.size() == events.size(), spec.id + " reference")
		var injected := Runner.run(spec, Adapter.new(), true)
		_check(injected.error == "", spec.id + " adapter")
		# Expected failure index depends only on the public matrix order.
		var dimensions: PackedStringArray = spec.title.split(" / ")
		if dimensions[1] == "torn":
			var offset := int({"fresh": 0, "empty": 1, "migrated": 3}[dimensions[0]])
			var at := offset + (4 if dimensions[2] == "different" else 3)
			_check(not injected.passed and injected.first_failure == at,
				spec.id + " first double delivery")
			_check(injected.steps[at - 1].differences.has("balance"), spec.id + " wallet")
			if not injected.passed:
				detected += 1
		else:
			_check(injected.passed, spec.id + " unaffected control")
	_check(detected == 36, "36 injected faults")
	print("Lab matrix: %d event streams, %d injected faults detected" % [sequences.size(), detected])


func _simulation() -> void:
	var result := Lab.simulate(42, 5)
	_check(result == Lab.simulate(42, 5) and result != Lab.simulate(43, 5), "seed repeatability")
	var income := [20, 38, 37, 25, 22]
	var balances := [0, 38, 75, 0, 22]
	for i in 5:
		_check(result.daily[i].income == income[i] and result.daily[i].balance == balances[i],
			"day %d reference" % (i + 1))
	_check(result.summary == {"balance": 22, "earned": 142, "spent": 200, "items": 2,
		"first_purchase_day": 1, "blocked_days": 3, "min_balance": 0, "max_wait_days": 2},
		"five-day oracle")
	var blocked: Dictionary = Lab.simulate(1, 7, {"income": 0, "variance": 0}).summary
	_check(blocked.first_purchase_day == 0 and blocked.max_wait_days == 7, "unreached")
	var large: Dictionary = Lab.simulate(2147483646, 3650, {"income": 1000000, "variance": 0}).summary
	_check(large.earned == 3650000000 and large.balance == 80 + large.earned - large.spent,
		"64-bit accounting")
	for input in [-1, 0, 2147483647]:
		_check(Lab.simulate(input).error == "invalid_seed", "seed bounds")
	for days in [0, -1, 3651]:
		_check(Lab.simulate(42, days).error == "invalid_days", "day bounds")
	for config in [{"price": 0}, {"initial": -1}, {"variance": 31}, {"income": 1000001},
			{"wrong": 5}, {"price": true}, {"price": 1.0}]:
		_check(Lab.compare(42, 5, config).error == "invalid_config", "bad baseline")
		_check(Lab.compare(42, 5, {}, config).error == "invalid_config", "bad candidate")


func _versions() -> void:
	var same := Lab.compare(42, 5, {}, {})
	_check(not same.changed and same.first_changed_day == 0 and same.differences.is_empty(), "equal")
	var changed := Lab.compare(42, 5)
	_check(changed.changed and changed.first_changed_day == 1, "first divergence")
	for i in 5:
		_check(changed.baseline.daily[i].income == changed.candidate.daily[i].income, "paired input")
	var delayed := Lab.compare(42, 1, {"price": 125}, {"price": 126})
	_check(delayed.changed and delayed.first_changed_day == 0, "config change without state drift")
	var changes := Lab.diff({"a/b~": [1, 2], "x": null}, {"a/b~": [1, 2.0, 7], "z": null})
	_check(changes == [
		{"path": "/a~1b~0/1", "kind": "changed", "before": 2, "after": 2.0},
		{"path": "/a~1b~0/2", "kind": "added", "before": null, "after": 7},
		{"path": "/x", "kind": "removed", "before": null, "after": null},
		{"path": "/z", "kind": "added", "before": null, "after": null}], "typed pointer diff")
