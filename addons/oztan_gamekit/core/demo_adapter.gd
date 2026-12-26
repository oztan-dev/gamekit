@tool
extends RefCounted
## Synthetic fixture. Neither the checkpoint nor the backup ever touches disk.

var _state: Dictionary
var _checkpoint: Dictionary
var _backup: Dictionary
var _faulty: bool
var _sessions: Dictionary
var _background: bool
var _invalid_sessions: int


func _init() -> void:
	reset()


func reset(faulty: bool = false) -> void:
	_faulty = faulty
	_state = {
		"balance": 80, "items": 0, "deliveries": 0, "schema": 2,
		"ledger": {}, "conflicts": 0, "last_hour": 0,
		"pending": false, "denied": false, "cancelled": false,
		"ack_pending": false, "ack_attempts": 0,
	}
	_sessions = {}
	_background = false
	_invalid_sessions = 0
	_save()
	_backup = _checkpoint.duplicate(true)


func _save() -> void:
	_checkpoint = _state.duplicate(true)


func _grant(key: String, amount: int) -> bool:
	if _state.ledger.has(key):
		if _state.ledger[key] != amount:
			_state.conflicts += 1
		return false
	_state.balance += amount
	_state.deliveries += 1
	_state.ledger[key] = amount
	return true


func _load() -> void:
	var loaded := _checkpoint if not _checkpoint.is_empty() else _backup
	if not loaded.is_empty():
		_state = loaded.duplicate(true)
	_sessions.clear()
	_background = false


func _migrate() -> void:
	if _state.schema != 1:
		return
	_state.ledger = _state.old_receipts.duplicate(true)
	_state.erase("old_receipts")
	_state.schema = 2


func _store(event: Dictionary) -> bool:
	match event.get("status", ""):
		"pending", "unavailable":
			_state.pending = true
		"cancelled":
			_state.pending = false
			_state.cancelled = true
		"denied":
			_state.pending = false
			_state.denied = true
		"verified":
			_state.pending = false
			if _grant("store:" + str(event.id), event.amount):
				_state.ack_pending = true
				_state.ack_attempts += 1
		_:
			return false
	_save()
	return true


func apply_event(event: Dictionary) -> Dictionary:
	var key := str(event.get("id", ""))
	var supported := true
	var recovered := false
	var recovery_error := false
	match event.get("type", ""):
		"reward":
			var reward_key := "reward:" + key
			var granted := _grant(reward_key, event.amount)
			_save()
			# Deliberately torn snapshot in the negative control. The running
			# process still knows it delivered the reward until the restart.
			if granted and _faulty and event.get("interrupt", false):
				_checkpoint.ledger.erase(reward_key)
		"restart":
			recovered = _checkpoint.is_empty() and not _backup.is_empty()
			recovery_error = _checkpoint.is_empty() and _backup.is_empty()
			_load()
		"buy":
			if _state.balance >= event.price:
				_state.balance -= event.price
				_state.items += 1
				if event.get("cut", "") != "before":
					_save()
			_load()
		"empty":
			_state.balance = 0
			_save()
		"legacy":
			_state.schema = 1
			_state.items = 1
			_state.old_receipts = {"reward:old": 20}
			_state.erase("ledger")
			_state.deliveries = 1
			_save()
		"migrate":
			_migrate()
			_save()
		"save":
			_save()
		"corrupt":
			_checkpoint.clear()
			if event.get("both", false):
				_backup.clear()
		"offline":
			var elapsed := maxi(0, int(event.hour) - int(_state.last_hour))
			if elapsed > 0:
				_state.balance += mini(elapsed, event.cap) * int(event.rate)
				_state.last_hour = event.hour
				_save()
		"ad_open":
			if not _background and not key.is_empty() and not _sessions.has(key):
				_sessions[key] = "open"
			else:
				_invalid_sessions += 1
		"ad_fail", "ad_close":
			if _sessions.get(key) == "open":
				_sessions[key] = "failed" if event.type == "ad_fail" else "closed"
			else:
				_invalid_sessions += 1
		"ad_reward":
			if _sessions.get(key) in ["open", "closed"]:
				_grant("ad:" + key, event.amount)
				_save()
			else:
				_invalid_sessions += 1
		"background":
			_background = true
		"resume":
			_background = false
		"store":
			supported = _store(event)
		"retry_ack":
			if _state.ack_pending:
				_state.ack_attempts += 1
				_state.ack_pending = false
				_save()
		_:
			supported = false
	var result := {
		"recovered": recovered, "recovery_error": recovery_error,
		"invalid_sessions": _invalid_sessions, "ad_active": _sessions.values().has("open"),
		"unsupported": not supported,
	}
	for field in _state:
		if typeof(_state[field]) in [TYPE_INT, TYPE_BOOL]:
			result[field] = _state[field]
	return result
