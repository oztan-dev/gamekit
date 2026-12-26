extends SceneTree
## Synthetic ledger only. The parent kills this process once it signals readiness.

const EVENT := "synthetic-reward-001"
var sandbox: String
var deadline: int

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or args[0].length() != 32 or not args[0].is_valid_hex_number(false):
		quit(2)
		return
	sandbox = "user://gamekit-restart-" + args[0] + "/"
	deadline = Time.get_ticks_msec() + 15000
	var mode := args[1]
	if mode not in ["before", "after", "split", "recover"] or not _run(mode):
		quit(3)
	elif mode == "recover":
		quit(0)

func _process(_delta: float) -> bool:
	# Bound the lifetime even if the parent unexpectedly disappears.
	if Time.get_ticks_msec() >= deadline:
		quit(4)
	return false

func _write(name: String, contents: String) -> bool:
	var file := FileAccess.open(sandbox + name, FileAccess.WRITE)
	if not file:
		return false
	var ok := file.store_string(contents)
	file.flush()
	ok = ok and file.get_error() == OK
	file.close()
	return ok

func _run(mode: String) -> bool:
	var current := sandbox + "ledger.json"
	if not FileAccess.file_exists(current):
		return false
	var state: Variant = JSON.parse_string(FileAccess.get_file_as_string(current))
	if not state is Dictionary or not state.get("seen") is Array or not state.has("balance"):
		return false
	if EVENT not in state.seen:
		state.balance = int(state.balance) + 20
		# Negative control deliberately commits money without the deduplication key.
		if mode != "split":
			state.seen.append(EVENT)
		if not _write("staged.json", JSON.stringify(state)):
			return false
		if mode != "before":
			var dir := DirAccess.open(sandbox)
			if not dir or dir.rename("staged.json", "ledger.json") != OK:
				return false
	return mode == "recover" or _write("ready", mode)
