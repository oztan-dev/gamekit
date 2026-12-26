@tool
extends RefCounted
## All game rules live here. A null store uses two private in-memory slots.
var store: Object
var slots := [{}, {}]
var state := {}
var error := false
var duplicate := false
var interrupted := false

func _init(storage: Object = null) -> void:
	store = storage
	reset()

func reset(_faulty: bool = false) -> void:
	slots = [{}, {}]
	duplicate = false
	interrupted = false
	error = false
	_load()

func _initial() -> Dictionary:
	return {"schema": 2, "revision": 0, "balance": 80, "parcels": 0,
		"deliveries": 0, "pending": false}

func _load() -> void:
	var latest := {}
	var present := false
	for i in 2:
		var slot: Dictionary = store.read(i) if store != null else slots[i]
		if slot.is_empty():
			continue
		present = true
		if not _valid(slot):
			continue
		if latest.is_empty() or slot.revision > latest.revision:
			latest = slot.duplicate(true)
	if latest.is_empty():
		state = _initial()
		error = present
		return
	state = latest
	error = false
	if state.schema == 1:
		var converted := state.duplicate(true)
		converted.schema = 2
		converted.balance = converted.coins
		converted.erase("coins")
		converted.pending = false
		_commit(converted)
	elif state.pending:
		# The delivery is durable. Replay the exact receipt before acknowledging.
		_pay(state.deliveries, false)

func _valid(record: Dictionary) -> bool:
	for field in ["schema", "revision", "deliveries", "parcels"]:
		if not record.get(field) is int or record[field] < 0:
			return false
	if record.parcels > 3 or record.revision >= 9007199254740991:
		return false
	if record.schema == 1:
		return record.get("coins") is int and record.coins >= 0
	return record.schema == 2 and record.get("balance") is int and record.balance >= 0 \
		and record.get("pending") is bool and (not record.pending or record.deliveries > 0)

func _commit(next: Dictionary) -> void:
	next.revision = state.revision + 1
	var index: int = next.revision % 2
	if store != null:
		if not store.write(index, next):
			error = true
			return
	else:
		slots[index] = next.duplicate(true)
	state = next

func _pay(receipt: int, cut: bool) -> void:
	# Shipments are strictly sequential. No growing list of receipt IDs is needed.
	if receipt > 0 and receipt <= state.deliveries:
		duplicate = true
	elif receipt == state.deliveries + 1 and state.parcels == 3:
		var paid := state.duplicate(true)
		paid.deliveries = receipt
		paid.parcels = 0
		paid.balance += 20
		paid.pending = true
		_commit(paid)
		if error or cut:
			interrupted = cut and not error
			return
	else:
		return
	if state.pending and receipt == state.deliveries:
		var acknowledged := state.duplicate(true)
		acknowledged.pending = false
		_commit(acknowledged)

func apply_event(event: Dictionary) -> Dictionary:
	duplicate = false
	interrupted = false
	var kind: String = event.get("type", "")
	if kind == "restart":
		_load()
	elif not error and not state.pending:
		match kind:
			"collect":
				if state.parcels < 3:
					var packed := state.duplicate(true)
					packed.parcels += 1
					_commit(packed)
			"send":
				_pay(state.deliveries + 1, event.get("interrupt", false))
			"repeat":
				_pay(state.deliveries, false)
			"legacy":
				if store != null or state.revision != 0:
					return {"unsupported": true}
				slots[1] = {"schema": 1, "revision": 1, "coins": 100,
					"deliveries": 1, "parcels": 2}
				_load()
			_:
				return {"unsupported": true}
	return {"balance": state.get("balance", 0), "deliveries": state.deliveries,
		"parcels": state.parcels, "pending": state.get("pending", false),
		"schema": state.schema, "duplicate": duplicate, "error": error,
		"interrupted": interrupted}
