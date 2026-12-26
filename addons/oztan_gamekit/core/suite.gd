@tool
extends RefCounted

const Catalog = preload("catalog.gd")
const Adapter = preload("demo_adapter.gd")
const Runner = preload("runner.gd")

static func catalog() -> Array:
	return Catalog.catalog()

static func run_case(id: String, faulty: bool = false) -> Dictionary:
	for spec in catalog():
		if spec.id == id:
			return Runner.run(spec, Adapter.new(), faulty and id == "01")
	var invalid := Runner.run({}, null)
	invalid.error = "unknown_case"
	return invalid
