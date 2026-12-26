@tool
extends RefCounted
## Synchronous, local scenarios. Adapters are trusted game code, not downloaded data.
## Only expected integer / boolean fields may enter a report. Labels are public.

const MAX_STEPS := 1024
const MAX_FIELDS := 32
const MAX_SAFE_INT := 9007199254740991

static func _metric(value: Variant) -> bool:
	return value is bool or (value is int and value >= -MAX_SAFE_INT and value <= MAX_SAFE_INT)

static func _text(value: Variant, limit: int) -> bool:
	return value is String and not value.strip_edges().is_empty() and value.length() <= limit and not value.contains("\n") and not value.contains("\r")

static func validate(spec: Dictionary) -> String:
	if not _text(spec.get("id"), 64) or not _text(spec.get("title"), 160):
		return "invalid_identity"
	var steps: Variant = spec.get("steps")
	if not steps is Array or steps.is_empty() or steps.size() > MAX_STEPS:
		return "invalid_steps"
	for step in steps:
		if not step is Dictionary or not _text(step.get("label"), 160):
			return "invalid_step"
		if not step.get("event") is Dictionary or step.event.is_empty():
			return "invalid_event"
		var fields: Variant = step.get("expected")
		if not fields is Dictionary or fields.is_empty() or fields.size() > MAX_FIELDS:
			return "invalid_expectation"
		for key in fields:
			if not _text(key, 48) or not key.is_valid_ascii_identifier() or not _metric(fields[key]):
				return "invalid_metric"
	return ""

static func run(spec: Dictionary, adapter: Object, faulty: bool = false) -> Dictionary:
	var result := {"format": 1, "id": "", "title": "", "passed": false,
		"first_failure": -1, "steps": [], "error": "", "faulty": faulty}
	result.error = validate(spec)
	if result.error != "":
		return result
	result.id = spec.id
	result.title = spec.title
	if not is_instance_valid(adapter) or not adapter.has_method("reset") or not adapter.has_method("apply_event"):
		result.error = "invalid_adapter"
		return result
	var plan: Array = spec.steps.duplicate(true)
	adapter.call("reset", faulty)
	for step in plan:
		var raw: Variant = adapter.call("apply_event", step.event.duplicate(true))
		var actual := {}
		var differences := []
		if raw is Dictionary and raw.get("unsupported", false):
			differences.append("unsupported")
			result.error = "unsupported_event"
		for key in step.expected:
			var value: Variant = raw.get(key) if raw is Dictionary else null
			actual[key] = value if _metric(value) else null
			if typeof(actual[key]) != typeof(step.expected[key]) or actual[key] != step.expected[key]:
				differences.append(key)
		var index: int = result.steps.size() + 1
		result.steps.append({"index": index, "label": step.label, "expected": step.expected,
			"actual": actual, "passed": differences.is_empty(), "differences": differences})
		if not differences.is_empty() and result.first_failure == -1:
			result.first_failure = index
		if result.error != "":
			break
		if not raw is Dictionary:
			result.error = "invalid_observation"
			break
	result.passed = result.first_failure == -1 and result.error == ""
	return result
