extends SceneTree
## Confirm that each assertion suite catches a deliberately broken behavior.
const Suite = preload("res://addons/oztan_gamekit/core/suite.gd")
const Runner = preload("res://addons/oztan_gamekit/core/runner.gd")

class Broken:
	extends "res://addons/oztan_gamekit/core/demo_adapter.gd"
	var mode: String
	func apply_event(event: Dictionary) -> Dictionary:
		match mode:
			"02":
				event.id = str(event.amount) # Collapse equal rewards under one key.
			"06":
				if event.type == "migrate":
					_state.items = 0
			"11":
				if event.type == "ad_close":
					_grant("ad:" + str(event.id), 20)
			"14":
				if event.get("status") == "verified":
					return super.apply_event({"type": "save"})
		return super.apply_event(event)

func _initialize() -> void:
	var cases := {"01": 3, "02": 2, "06": 2, "11": 4, "14": 2}
	var detected := 0
	for spec in Suite.catalog():
		if not cases.has(spec.id):
			continue
		var adapter := Broken.new()
		adapter.mode = spec.id
		var report := Runner.run(spec, adapter, spec.id == "01")
		if not report.passed and report.error == "" and report.first_failure == cases[spec.id]:
			detected += 1
		else:
			printerr("Unexpected result: ", spec.id, " at ", report.first_failure)
	print("Mutations detected: %d/5" % detected)
	quit(0 if detected == 5 else 1)
