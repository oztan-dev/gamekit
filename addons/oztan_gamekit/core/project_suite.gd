@tool
extends RefCounted
## Optional trusted, project-local provider. No scanning or remote scripts.
const Builtins = preload("suite.gd")
const Runner = preload("runner.gd")
const SETTING := "oztan_gamekit/provider"
const FAULT_ID := "_provider_error"

static func _invalid() -> Array:
	return [{"id": FAULT_ID, "title": "Invalid project provider", "steps": []}]

static func _provider() -> Variant:
	var path: Variant = ProjectSettings.get_setting(SETTING, "")
	if not path is String or not path.begins_with("res://") or not path.ends_with(".gd") or ".." in path:
		return null
	if not ResourceLoader.exists(path):
		return null
	var script := load(path) as GDScript
	if script == null or not script.is_tool() or not script.can_instantiate() or script.get_instance_base_type() != "RefCounted":
		return null
	var provider: Variant = script.new()
	if not is_instance_valid(provider) or not provider.has_method("catalog") or not provider.has_method("create_adapter"):
		return null
	return provider

static func _extra(provider: Variant) -> Array:
	if provider == null:
		return _invalid()
	var specs: Variant = provider.call("catalog")
	if not specs is Array or specs.is_empty() or specs.size() > 256:
		return _invalid()
	var seen := {FAULT_ID: true}
	for spec in Builtins.catalog():
		seen[spec.id] = true
	for spec in specs:
		if not spec is Dictionary or Runner.validate(spec) != "" or seen.has(spec.id):
			return _invalid()
		seen[spec.id] = true
	return specs

static func catalog() -> Array:
	var cases := Builtins.catalog()
	if ProjectSettings.get_setting(SETTING, "") != "":
		cases.append_array(_extra(_provider()))
	return cases

static func run_case(id: String, faulty: bool = false) -> Dictionary:
	if ProjectSettings.get_setting(SETTING, "") != "":
		for item in Builtins.catalog():
			if item.id == id:
				return Builtins.run_case(id, faulty)
		var provider: Variant = _provider()
		for spec in _extra(provider):
			if spec.id == FAULT_ID:
				var failure := Runner.run({}, null)
				failure.merge({"id": FAULT_ID, "title": spec.title, "error": "invalid_provider"}, true)
				return failure
			if spec.id == id:
				var adapter: Variant = provider.call("create_adapter", id)
				return Runner.run(spec, adapter if adapter is RefCounted else null)
	return Builtins.run_case(id, faulty)
