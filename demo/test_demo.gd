extends SceneTree
const Runner = preload("res://addons/oztan_gamekit/core/runner.gd")
const Provider = preload("res://demo/provider.gd")

func _initialize() -> void:
	var provider := Provider.new()
	var count := 0
	for spec in provider.catalog():
		var report := Runner.run(spec, provider.create_adapter(spec.id))
		if not report.passed or report.steps.size() != spec.steps.size():
			printerr(report)
			quit(1)
			return
		count += report.steps.size()
		print(spec.id, " OK")
	if not _test_disk():
		printerr("Lantern Post disk recovery failed")
		quit(1)
		return
	print("Lantern Post disk recovery OK")
	print("Lantern Post: ", count, " steps")
	quit(0 if count == 25 else 1)

func _test_disk() -> bool:
	var disk := preload("res://demo/storage.gd").new()
	disk._directory = "user://lantern_post_test_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	if DirAccess.dir_exists_absolute(disk._directory):
		return false
	var ok := _exercise(disk)
	for i in 2:
		var path: String = disk._directory.path_join("shipment%d.dat" % i)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(disk._directory)
	return ok

func _exercise(disk: RefCounted) -> bool:
	var post := preload("res://demo/post.gd")
	var fixture := {"schema": 1, "coins": 100, "deliveries": 1, "parcels": 2, "revision": 1}
	if not disk.write(1, fixture):
		return false
	var game := post.new(disk)
	if game.error or game.state.schema != 2 or game.state.balance != 100:
		return false
	game.apply_event({"type": "collect"})
	var cut: Dictionary = game.apply_event({"type": "send", "interrupt": true})
	if not cut.pending or not cut.interrupted or cut.balance != 120:
		return false
	game = post.new(disk)
	var replay: Dictionary = game.apply_event({"type": "repeat"})
	if game.error or not replay.duplicate or replay.pending or replay.balance != 120:
		return false
	var latest: String = disk._directory.path_join("shipment%d.dat" % (game.state.revision % 2))
	var file := FileAccess.open(latest, FileAccess.WRITE)
	if not file:
		return false
	file.store_8(0)
	file.close()
	game = post.new(disk)
	return not game.error and game.state.deliveries == 2 and game.state.balance == 120 and not game.state.pending
