extends SceneTree
## A process-death experiment, not a guarantee about filesystem power loss.

func _initialize() -> void:
	var ok := true
	for mode in ["before", "after", "split"]:
		var token := Crypto.new().generate_random_bytes(16).hex_encode()
		var sandbox := "user://gamekit-restart-" + token + "/"
		if DirAccess.make_dir_absolute(sandbox) != OK:
			push_error("Could not create a fresh test directory.")
			quit(1)
			return
		var passed := _case(sandbox, token, mode)
		for name in ["ledger.json", "staged.json", "ready", "interrupted.log", "recovery.log"]:
			if FileAccess.file_exists(sandbox + name):
				DirAccess.remove_absolute(sandbox + name)
		if DirAccess.remove_absolute(sandbox) != OK or not passed:
			push_error("Restart scenario failed: " + mode)
			ok = false
	quit(0 if ok else 1)

func _args(sandbox: String, token: String, mode: String) -> PackedStringArray:
	var log_name := "recovery.log" if mode == "recover" else "interrupted.log"
	return PackedStringArray([
		"--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--log-file", ProjectSettings.globalize_path(sandbox + log_name),
		"--script", "res://tests/worker.gd", "--", token, mode
	])

func _matches(path: String, balance: int, seen: Array) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var state: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return state is Dictionary and state.get("balance") == balance and state.get("seen") == seen

func _case(sandbox: String, token: String, mode: String) -> bool:
	var current := sandbox + "ledger.json"
	var seed := FileAccess.open(current, FileAccess.WRITE)
	if not seed:
		return false
	seed.store_string('{"balance":80,"seen":[]}')
	seed.close()
	var exe := OS.get_executable_path()
	var pid := OS.create_process(exe, _args(sandbox, token, mode))
	if pid <= 0:
		return false
	var ready := sandbox + "ready"
	var deadline := Time.get_ticks_msec() + 10000
	var signaled := false
	while Time.get_ticks_msec() < deadline and OS.is_process_running(pid):
		if FileAccess.file_exists(ready) and FileAccess.get_file_as_string(ready) == mode:
			signaled = true
			break
		OS.delay_msec(10)
	if not OS.is_process_running(pid) or OS.kill(pid) != OK:
		return false
	if not signaled:
		return false
	var one := ["synthetic-reward-001"]
	if mode == "before":
		if not _matches(current, 80, []) or not _matches(sandbox + "staged.json", 100, one):
			return false
	elif not _matches(current, 100, one if mode == "after" else []):
		return false
	var output := []
	if OS.execute(exe, _args(sandbox, token, "recover"), output, true) != 0:
		push_error(str(output))
		return false
	var expected := 120 if mode == "split" else 100
	if not _matches(current, expected, one):
		return false
	print("PASS restart %s: balance=%d, unique IDs=1%s" % [
		mode, expected, " (double grant detected)" if mode == "split" else ""
	])
	return true
