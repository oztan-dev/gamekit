extends SceneTree

const Runner = preload("res://addons/oztan_gamekit/core/runner.gd")
const Suite = preload("res://addons/oztan_gamekit/core/suite.gd")
var failures := 0
var checks := 0

class Probe:
	extends RefCounted
	var calls := 0
	func reset(_faulty: bool) -> void:
		calls = 0
	func apply_event(event: Dictionary) -> Dictionary:
		calls += 1
		event.erase("private")
		return {"balance": calls, "secret": "must-not-leak", "other": 9823100,
			"unsupported": event.get("skip", false)}

func check(ok: bool, context: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", context)

func _initialize() -> void:
	var adapter := Probe.new()
	var step := {"label": "observe", "event": {"private": "token-EXAMPLE"}, "expected": {"balance": 1}}
	var spec := {"id": "probe", "title": "Contract", "steps": [step]}
	var copy := spec.duplicate(true)
	var r := Runner.run(spec, adapter)
	check(r.passed and r.first_failure == -1, "positive control")
	check(spec == copy, "immutable event")
	var serialized := JSON.stringify(r)
	for hidden in ["token-EXAMPLE", "must-not-leak", "9823100"]:
		check(not serialized.contains(hidden), "report minimization")
	step.expected = {"missing": false}
	check(not Runner.run(spec, adapter).passed, "missing field")
	step.expected = {"balance": true}
	check(not Runner.run(spec, adapter).passed, "bool is not integer")
	step.expected = {"secret": 1}
	check(Runner.run(spec, adapter).steps[0].actual.secret == null, "redact string")
	step.expected = {"balance": 1}
	step.event.skip = true
	check(Runner.run(spec, adapter).error == "unsupported_event", "unsupported cannot pass")
	step.event.erase("skip")
	for bad in [{}, {"value": 1.5}, {"value": "text"}, {"value": 9007199254740992}]:
		step.expected = bad
		adapter.calls = 42
		check(not Runner.run(spec, adapter).passed and adapter.calls == 42, "reject before execution")
	check(not Runner.run(copy, null).passed, "invalid adapter")
	check(not Runner.run({}, adapter).passed, "empty spec")
	check(Suite.run_case("xx").error == "unknown_case", "unknown id")
	var suite := Suite.catalog()
	check(suite.size() == 16, "suite size")
	for i in suite.size():
		var id := "%02d" % (i + 1)
		check(suite[i].id == id, "ordered unique id " + id)
		var report := Suite.run_case(id)
		check(report.passed and report.steps.size() == suite[i].steps.size(), "scenario " + id)
		check(report == Suite.run_case(id), "repeat " + id)
	var fault := Suite.run_case("01", true)
	check(not fault.passed and fault.first_failure == 3, "first divergence")
	check(fault.steps[2].actual.balance == 120 and fault.steps[2].expected.balance == 100, "torn save")
	print("Contract checks: %d, failures: %d" % [checks, failures])
	quit(1 if failures else 0)
