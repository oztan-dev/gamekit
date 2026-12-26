extends SceneTree
const Suite = preload("res://addons/oztan_gamekit/core/project_suite.gd")

func _initialize() -> void:
	var failures := 0
	for path in ["user://outside.gd", "res://../outside.gd", "res://no_such_provider.gd", "res://addons/oztan_gamekit/core/runner.gd"]:
		ProjectSettings.set_setting(Suite.SETTING, path)
		var invalid: Dictionary = Suite.catalog().back()
		if invalid.id != Suite.FAULT_ID or Suite.run_case(invalid.id).error != "invalid_provider":
			failures += 1
	ProjectSettings.set_setting(Suite.SETTING, "")
	if Suite.catalog().size() != 16 or Suite.run_case("D01").passed:
		failures += 1
	ProjectSettings.set_setting(Suite.SETTING, "res://demo/provider.gd")
	var items := Suite.catalog()
	if items.size() < 20:
		failures += 1
	for entry in items:
		if not Suite.run_case(entry.id).passed:
			failures += 1
	print("Provider failures: ", failures)
	quit(1 if failures else 0)
