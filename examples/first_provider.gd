@tool
extends RefCounted
## Copy this file to res://first_provider.gd in a disposable test project.

class Wallet:
	extends RefCounted
	var balance := 80
	var receipts := {}

	func grant(receipt: String, amount: int) -> void:
		if receipts.has(receipt):
			return
		receipts[receipt] = true
		balance += amount

class Adapter:
	extends RefCounted
	var wallet: Wallet

	func reset(_faulty: bool) -> void:
		wallet = Wallet.new()

	func apply_event(event: Dictionary) -> Dictionary:
		wallet.grant(event.receipt, event.amount)
		return {"balance": wallet.balance, "unique_receipts": wallet.receipts.size()}

func create_adapter(_id: String) -> RefCounted:
	return Adapter.new()

func _step(label: String, receipt: String, balance: int, count: int) -> Dictionary:
	return {"label": label, "event": {"receipt": receipt, "amount": 20},
		"expected": {"balance": balance, "unique_receipts": count}}

func catalog() -> Array:
	return [{"id": "W01", "title": "One payout per receipt", "steps": [
		_step("Pay A", "A", 100, 1),
		_step("Retry A", "A", 100, 1),
		_step("Pay B for the same amount", "B", 120, 2),
		_step("Retry A after B", "A", 120, 2),
	]}]
