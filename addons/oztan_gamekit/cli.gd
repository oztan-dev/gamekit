extends SceneTree

const ProjectSuite = preload("core/project_suite.gd")
const Builtins = preload("core/suite.gd")
const Lab = preload("core/lab.gd")
const Runner = preload("core/runner.gd")
const Adapter = preload("core/demo_adapter.gd")

func _initialize() -> void:
	var options := {}
	for arg in OS.get_cmdline_user_args():
		var key := arg.get_slice("=", 0)
		if options.has(key):
			return _invalid()
		if key in ["--faulty", "--matrix", "--builtin", "--compare", "--simulate"]:
			if arg != key:
				return _invalid()
			options[key] = true
		elif key in ["--case", "--repeat", "--days", "--seed", "--price"]:
			var value := arg.trim_prefix(key + "=")
			if value.is_empty() or value == arg or (key != "--case" and (not value.is_valid_int() or value.length() > 10)):
				return _invalid()
			options[key] = value
		else:
			return _invalid()
	var modes := 0
	for key in ["--matrix", "--builtin", "--compare", "--simulate"]:
		modes += int(options.has(key))
	if modes > 1:
		return _invalid()
	if options.has("--compare") or options.has("--simulate"):
		if options.has("--case") or options.has("--repeat") or options.has("--faulty"):
			return _invalid()
		var seed_value := int(options.get("--seed", "42"))
		var days := int(options.get("--days", "30"))
		var config := {}
		if options.has("--price"):
			config["price"] = int(options["--price"])
		var output: Dictionary
		if options.has("--simulate"):
			output = Lab.simulate(seed_value, days, config)
		else:
			output = Lab.compare(seed_value, days, {}, config if not config.is_empty() else {"price": 125})
		print(JSON.stringify(output))
		quit(0 if output.get("error", "invalid") == "" else 2)
		return
	if options.has("--days") or options.has("--seed") or options.has("--price"):
		return _invalid()
	var chosen: String = options.get("--case", "")
	var faulty := options.has("--faulty")
	var count := int(options.get("--repeat", "1"))
	var matrix := options.has("--matrix")
	var builtin := options.has("--builtin")
	if count < 1 or count > 1000 or (faulty and (matrix or chosen not in ["", "01"])):
		return _invalid()
	var reports := []
	var failed := 0
	var executions := 0
	var cases := Lab.catalog() if matrix else (Builtins.catalog() if builtin else ProjectSuite.catalog())
	for spec in cases:
		if chosen != "" and spec.id != chosen:
			continue
		var baseline := {}
		for iteration in count:
			executions += 1
			var result: Dictionary
			if matrix:
				result = Runner.run(spec, Adapter.new())
			elif builtin:
				result = Builtins.run_case(spec.id, faulty)
			else:
				result = ProjectSuite.run_case(spec.id, faulty)
			if not result.has("passed"):
				return _invalid()
			if iteration == 0:
				baseline = result
			elif baseline != result:
				baseline.error = "unstable_replay"
				baseline.passed = false
				break
		if not baseline.passed:
			failed += 1
		reports.append(baseline)
	if reports.is_empty():
		return _invalid()
	print(JSON.stringify({"format": 1, "engine": Engine.get_version_info().string,
		"failed": failed, "executions": executions, "cases": reports}))
	quit(1 if failed > 0 else 0)

func _invalid() -> void:
	printerr("Usage: -- [--builtin|--matrix] [--case=ID] [--faulty] [--repeat=1..1000] OR -- [--simulate|--compare] [--seed=N] [--days=N] [--price=N]")
	quit(2)
