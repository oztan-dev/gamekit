extends SceneTree
## Independent integration example. No sample economy or store service is required.
const Runner = preload("res://addons/oztan_gamekit/core/runner.gd")

class StampBook:
	extends RefCounted
	var days := {}
	func claim(day: int) -> void:
		days[day] = true

class StampAdapter:
	extends RefCounted
	var book: StampBook
	func reset(_faulty: bool) -> void:
		book = StampBook.new()
	func apply_event(event: Dictionary) -> Dictionary:
		if not event.get("day") is int:
			return {"unsupported": true}
		book.claim(event.day)
		return {"stamps": book.days.size()}

func _initialize() -> void:
	var scenario := {"id": "daily", "title": "Günlük damga", "steps": [
		{"label": "İlk ziyaret", "event": {"day": 7}, "expected": {"stamps": 1}},
		{"label": "Aynı gün", "event": {"day": 7}, "expected": {"stamps": 1}},
		{"label": "Ertesi gün", "event": {"day": 8}, "expected": {"stamps": 2}},
	]}
	var report := Runner.run(scenario, StampAdapter.new())
	print(JSON.stringify(report))
	quit(0 if report.passed else 1)
