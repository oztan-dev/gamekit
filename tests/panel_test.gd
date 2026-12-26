extends SceneTree
## Smoke-test real controls without writing to the system clipboard.

const GameKitPanel := preload("res://addons/oztan_gamekit/editor/panel.gd")

var _failures := 0


func _initialize() -> void:
	_test.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		_failures += 1


func _test() -> void:
	const PROVIDER := "oztan_gamekit/provider"
	var original: Variant = ProjectSettings.get_setting(PROVIDER, null)
	ProjectSettings.set_setting(PROVIDER, "")
	var panel := GameKitPanel.new()
	root.add_child(panel)
	panel.size = Vector2(1150, 450)
	await process_frame
	_check(panel._list.visible and not panel._picker.visible, "Wide layout")
	_check(panel._copy.disabled, "Copy requires a completed run")
	var cases: Array = panel._cases
	var first_label: String = cases[0].steps[0].label
	_check(panel._timeline.get_root().get_first_child().get_text(0).ends_with(first_label), "Step preview")

	panel._list.item_selected.emit(1)
	var toolbar := panel.get_child(0)
	toolbar.get_child(0).pressed.emit()
	_check(panel._results.size() == 1 and panel._results.has(cases[1].id), "Run only selected")
	_check(not panel._copy.disabled, "Report ready")
	panel.size.x = 520
	await process_frame
	_check(panel._picker.visible and not panel._list.visible, "Compact layout")
	_check(panel._picker.selected == 1, "Selection retained")
	panel._picker.item_selected.emit(0)
	_check(panel._copy.disabled, "Unrun report stays disabled")

	panel._fault.button_pressed = true
	toolbar.get_child(1).pressed.emit()
	_check(panel._results.size() == cases.size(), "Run all")
	for id in panel._results:
		_check(panel._results[id].passed == (id != "01"), "Injected fault scope " + id)
	var report: Dictionary = panel._results["01"]
	var row: TreeItem = panel._timeline.get_selected()
	_check(row != null and row.get_index() + 1 == report.first_failure, "First failure selected")
	_check(row != null and row.get_text(1) != row.get_text(2), "Expected and actual differ")
	_check(panel._diff.visible and "100 → 120" in panel._diff.text, "First divergent metric")
	panel._failures.button_pressed = true
	_check(panel._picker.item_count == 1 and panel._selected == 0, "Only the injected failure")
	panel._language.pressed.emit()
	_check(panel._run_one.text == "Run selected" and "Duplicate" in panel._heading.text, "English switch")
	_check("First failure" in panel._diff.text, "Language preserves results")
	panel._language.pressed.emit()
	panel._failures.button_pressed = false
	panel._fault.button_pressed = false
	_check(panel._copy.disabled and panel._results.size() == cases.size() - 1, "Stale report removed")
	toolbar.get_child(0).pressed.emit()
	_check(panel._results["01"].passed, "Clean rerun")
	panel._failures.button_pressed = true
	_check(panel._selected == -1 and panel._run_one.disabled and panel._copy.disabled, "No failures")
	panel._failures.button_pressed = false
	panel._search.text = "YETERSİZ"
	panel._search.text_changed.emit(panel._search.text)
	_check(panel._indices == [3], "Turkish title search")
	panel._reset.pressed.emit()
	_check(panel._results.is_empty() and panel._search.text == "" and not panel._fault.button_pressed, "Reset")
	_check(panel._checked_report("bad", {}).error == "invalid_report", "Reject malformed result")

	ProjectSettings.set_setting(PROVIDER, "res://demo/provider.gd")
	panel._reset.pressed.emit()
	panel._search.text = "D02"
	panel._search.text_changed.emit(panel._search.text)
	_check(panel._indices.size() == 1 and panel._selected >= cases.size(), "Project catalog")
	panel._run_one.pressed.emit()
	_check(panel._results.get("D02", {}).get("passed", false), "Run one project case")
	panel._run_every.pressed.emit()
	_check(panel._results.size() == panel._cases.size(), "Run all includes hidden cases")

	ProjectSettings.set_setting(PROVIDER, "res://missing_provider.gd")
	panel._reset.pressed.emit()
	panel._run_every.pressed.emit()
	_check(panel._diff.visible and panel._diff.text == "invalid_provider", "Invalid provider displayed")
	ProjectSettings.set_setting(PROVIDER, original)
	panel.queue_free()
	await process_frame
	print("Panel smoke test failures: ", _failures)
	quit(1 if _failures > 0 else 0)
