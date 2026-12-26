extends RefCounted
## A failed write to one slot leaves the other generation intact.
var _directory := "user://lantern_post"

func read(index: int) -> Dictionary:
	var path := _directory.path_join("shipment%d.dat" % index)
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() < 8 or file.get_length() > 4096:
		return {"invalid": true}
	var value: Variant = file.get_var(false)
	if value is Dictionary and not value.is_empty():
		return value
	return {"invalid": true}

func write(index: int, record: Dictionary) -> bool:
	if DirAccess.make_dir_recursive_absolute(_directory) != OK:
		return false
	var file := FileAccess.open(_directory.path_join("shipment%d.dat" % index), FileAccess.WRITE)
	if file == null:
		return false
	file.store_var(record, false)
	file.flush()
	var ok := file.get_error() == OK
	file.close()
	return ok and read(index) == record
