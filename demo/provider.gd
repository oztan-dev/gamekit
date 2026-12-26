@tool
extends RefCounted
const Post = preload("res://demo/post.gd")

func create_adapter(id: String) -> Object:
	return Post.new() if id in ["D01", "D02", "D03", "D04"] else null

func _step(kind: String, n: int, deliveries: int, extra: Dictionary = {}, cut := false) -> Dictionary:
	var expected := {"balance": 80 + deliveries * 20, "deliveries": deliveries,
		"parcels": n, "pending": cut, "schema": 2, "error": false, "interrupted": cut}
	expected.merge(extra)
	return {"label": kind + (" + interruption" if cut else ""),
		"event": {"type": kind, "interrupt": cut}, "expected": expected}

func _pack() -> Array:
	return [_step("collect", 1, 0), _step("collect", 2, 0), _step("collect", 3, 0)]

func catalog() -> Array:
	return [
		{"id": "D01", "title": "Lantern Post / One receipt, one reward",
			"steps": _pack() + [_step("send", 0, 1), _step("repeat", 0, 1, {"duplicate": true}),
				_step("restart", 0, 1)]},
		{"id": "D02", "title": "Lantern Post / Interrupted acknowledgement",
			"steps": _pack() + [_step("send", 0, 1, {}, true),
				_step("restart", 0, 1, {"duplicate": true}), _step("restart", 0, 1)]},
		{"id": "D03", "title": "Lantern Post / Migrate a v1 crate",
			"steps": [_step("legacy", 2, 1), _step("restart", 2, 1),
				_step("repeat", 2, 1, {"duplicate": true}), _step("collect", 3, 1),
				_step("send", 0, 2), _step("restart", 0, 2)]},
		{"id": "D04", "title": "Lantern Post / Capacity and early dispatch",
			"steps": [_step("send", 0, 0)] + _pack() + [_step("collect", 3, 0),
				_step("restart", 3, 0), _step("send", 0, 1)]},
	]
