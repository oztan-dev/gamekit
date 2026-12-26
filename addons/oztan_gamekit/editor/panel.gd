@tool
extends VBoxContainer

const Suite := preload("res://addons/oztan_gamekit/core/project_suite.gd")
const English := preload("english.gd")
const FAULT_CASE := "01"
const METRICS := {
	"balance": "Bakiye", "deliveries": "Teslim", "items": "Eşya",
	"conflicts": "Çakışma", "schema": "Şema", "recovered": "Kurtarıldı",
	"recovery_error": "Kurtarma hatası", "pending": "Beklemede",
	"denied": "Reddedildi", "cancelled": "İptal edildi",
	"ack_pending": "Onay bekliyor", "ack_attempts": "Onay denemesi",
	"invalid_sessions": "Geçersiz oturum", "ad_active": "Reklam etkin",
}

var _scale: float
var _cases: Array = []
var _indices: Array[int] = []
var _search := LineEdit.new()
var _failures := CheckButton.new()
var _reset := Button.new()
var _language := Button.new()
var _run_one := Button.new()
var _run_every := Button.new()
var _english := false
var _diff := Label.new()
var _results: Dictionary = {}
var _selected := 0
var _list := ItemList.new()
var _picker := OptionButton.new()
var _fault := CheckBox.new()
var _copy := Button.new()
var _summary := Label.new()
var _heading := Label.new()
var _timeline := Tree.new()


func _init(editor_scale: float = 1.0) -> void:
	_scale = editor_scale
	name = "OztanGameKit"
	custom_minimum_size.y = 240 * _scale

	var toolbar := HFlowContainer.new()
	add_child(toolbar)
	_run_one.pressed.connect(_run_selected)
	_run_every.pressed.connect(_run_all)
	_fault.toggled.connect(_fault_changed)
	_copy.pressed.connect(_copy_report)
	_reset.pressed.connect(_reset_view)
	_language.pressed.connect(_toggle_language)
	for control in [_run_one, _run_every, _fault, _copy, _reset, _language]:
		toolbar.add_child(control)

	var filters := HFlowContainer.new()
	add_child(filters)
	_search.custom_minimum_size.x = 220 * _scale
	_search.clear_button_enabled = true
	_search.text_changed.connect(func(_text: String): _refresh())
	_failures.toggled.connect(func(_on: bool): _refresh())
	filters.add_child(_search)
	filters.add_child(_failures)
	filters.add_child(_summary)

	# Keep the same selection in a compact dropdown and a wide side list.
	_picker.fit_to_longest_item = false
	_picker.clip_text = true
	_picker.item_selected.connect(_select_case)
	add_child(_picker)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(body)
	_list.custom_minimum_size.x = 260 * _scale
	_list.item_selected.connect(_select_case)
	body.add_child(_list)
	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(details)
	_heading.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	details.add_child(_heading)
	_diff.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	details.add_child(_diff)
	_timeline.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_timeline.columns = 4
	_timeline.hide_root = true
	_timeline.column_titles_visible = true
	_timeline.select_mode = Tree.SELECT_ROW
	for column in 4:
		_timeline.set_column_title_alignment(column, HORIZONTAL_ALIGNMENT_LEFT)
		_timeline.set_column_clip_content(column, true)
		_timeline.set_column_custom_minimum_width(column, roundi([115, 100, 100, 80][column] * _scale))
	_timeline.set_column_expand(3, false)
	details.add_child(_timeline)
	resized.connect(_adapt_layout)


func _ready() -> void:
	_adapt_layout()
	_localize()
	_reset_view()


func _label(text: String) -> String:
	return English.LABELS.get(text, text) if _english else text


func _toggle_language() -> void:
	_english = not _english
	_localize()
	_refresh()


func _localize() -> void:
	_language.text = "TR" if _english else "EN"
	_language.tooltip_text = "Türkçe" if _english else "English"
	_run_one.text = "Run selected" if _english else "Seçileni çalıştır"
	_run_every.text = "Run all" if _english else "Tümünü çalıştır"
	_run_every.tooltip_text = "Includes hidden cases" if _english else "Gizli senaryoları da çalıştırır"
	_fault.text = "Inject fault in 01" if _english else "01’e hata ekle"
	_fault.tooltip_text = "Rerun case 01 after toggling" if _english else "Değişiklikten sonra 01’i yeniden çalıştırın"
	_copy.text = "Copy JSON" if _english else "JSON kopyala"
	_copy.tooltip_text = "Copy selected report" if _english else "Seçili raporu kopyala"
	_reset.text = "Reset" if _english else "Sıfırla"
	_reset.tooltip_text = "Clear results and reload catalog" if _english else "Sonuçları temizle ve kataloğu yenile"
	_search.placeholder_text = "Search ID or title" if _english else "Kimlik veya başlık ara"
	_failures.text = "Failed only" if _english else "Yalnız hatalar"
	var headers := ["Step", "Expected", "Actual", "Result"] if _english else ["Adım", "Beklenen", "Gerçekleşen", "Sonuç"]
	for index in headers.size():
		_timeline.set_column_title(index, headers[index])


func _reset_view() -> void:
	_search.text = ""
	_failures.set_pressed_no_signal(false)
	_fault.set_pressed_no_signal(false)
	_results.clear()
	_cases = Suite.catalog()
	_selected = 0
	_refresh()


func _adapt_layout() -> void:
	_list.visible = size.x >= 850 * _scale
	_picker.visible = not _list.visible


func _select_case(index: int) -> void:
	if index < 0 or index >= _indices.size():
		return
	_selected = _indices[index]
	_list.select(index)
	_picker.select(index)
	_draw_timeline(_cases[_selected])


func _fault_changed(enabled: bool) -> void:
	_results.erase(FAULT_CASE)
	if enabled:
		_search.text = ""
		_failures.set_pressed_no_signal(false)
		for index in _cases.size():
			if _cases[index].id == FAULT_CASE:
				_selected = index
				break
	_refresh()


func _run_selected() -> void:
	if _selected >= 0:
		_execute(_cases[_selected].id)
		_refresh()


func _execute(id: String) -> void:
	var report: Dictionary = Suite.run_case(id, id == FAULT_CASE and _fault.button_pressed)
	_results[id] = _checked_report(id, report)


func _checked_report(id: String, report: Dictionary) -> Dictionary:
	var invalid := {"id": id, "passed": false, "first_failure": -1,
		"error": "invalid_report", "steps": []}
	if report.get("error") is String and not report.error.is_empty():
		invalid.error = report.error
	if not report.get("id") is String or report.id != id or not report.get("error", "") is String:
		return invalid
	if not report.get("passed") is bool or not report.get("steps") is Array:
		return invalid
	if not report.get("first_failure") is int or report.steps.is_empty():
		return invalid
	var first := -1
	for i in report.steps.size():
		var step: Variant = report.steps[i]
		if not step is Dictionary or not step.get("index") is int:
			return invalid
		if step.index != i + 1 or not step.get("label") is String:
			return invalid
		if not step.get("expected") is Dictionary or not step.get("actual") is Dictionary:
			return invalid
		if not step.get("differences") is Array or not step.get("passed") is bool:
			return invalid
		for key in step.expected.keys() + step.actual.keys() + step.differences:
			if not key is String:
				return invalid
		if not step.passed and first == -1:
			first = i + 1
	if report.first_failure != first or report.passed != (first == -1 and report.get("error", "") == ""):
		return invalid
	return report


func _run_all() -> void:
	var first_failed := -1
	for index in _cases.size():
		var id: String = _cases[index].id
		_execute(id)
		if not _results[id].passed and first_failed == -1:
			first_failed = index
	if first_failed >= 0:
		_selected = first_failed
	_refresh()


func _fold(text: String) -> String:
	return text.replace("İ", "i").replace("ı", "i").to_lower()


func _refresh() -> void:
	_list.clear()
	_picker.clear()
	_indices.clear()
	var passed := 0
	var query := _fold(_search.text.strip_edges())
	for index in _cases.size():
		var item: Dictionary = _cases[index]
		var caption := "%s   %s" % [item.id, _label(item.title)]
		var done := _results.has(item.id)
		var ok: bool = done and _results[item.id].passed
		passed += int(ok)
		if _failures.button_pressed and (not done or ok):
			continue
		if not query.is_empty() and not _fold(caption + " " + item.title).contains(query):
			continue
		_indices.append(index)
		if done:
			caption = ("✓  " if ok else "✗  ") + caption
		var row := _list.add_item(caption)
		if done:
			_list.set_item_custom_fg_color(row, _status_color(ok))
		_list.set_item_tooltip(row, caption)
		_picker.add_item(caption)
	var fmt := "%d passed  ·  %d failed  ·  %d pending" if _english else "%d geçti  ·  %d hata  ·  %d bekliyor"
	_summary.text = fmt % [passed, _results.size() - passed, _cases.size() - _results.size()]
	_run_one.disabled = _indices.is_empty()
	_run_every.disabled = _cases.is_empty()
	_picker.disabled = _indices.is_empty()
	if _indices.is_empty():
		_selected = -1
		_copy.disabled = true
		_timeline.clear()
		_heading.remove_theme_color_override("font_color")
		_heading.text = "No matches. Clear filters." if _english else "Eşleşme yok. Filtreleri kaldırın."
		_heading.tooltip_text = _heading.text
		_diff.hide()
		return
	_select_case(maxi(0, _indices.find(_selected)))
	_list.ensure_current_is_visible()


func _draw_timeline(item: Dictionary) -> void:
	_timeline.clear()
	var root := _timeline.create_item()
	_copy.disabled = not _results.has(item.id)
	_heading.text = "%s   %s" % [item.id, _label(item.title)]
	_diff.hide()
	_heading.remove_theme_color_override("font_color")
	if _copy.disabled:
		_heading.text += "  ·  Not run" if _english else "  ·  Çalıştırılmadı"
		for index in item.steps.size():
			var row := _timeline.create_item(root)
			_cell(row, 0, "%d. %s" % [index + 1, _label(item.steps[index].label)])
			_cell(row, 1, _describe(item.steps[index].expected))
			_cell(row, 2, "—")
			_cell(row, 3, "Pending" if _english else "Bekliyor")
	else:
		var result: Dictionary = _results[item.id]
		var status := "Passed" if _english else "Geçti"
		if not result.passed:
			status = "Failed" if _english else "Hata"
			_diff.show()
			_diff.add_theme_color_override("font_color", _status_color(false))
			_diff.text = _first_diff(result)
			_diff.tooltip_text = _diff.text
		_heading.text += "  ·  " + status
		_heading.add_theme_color_override("font_color", _status_color(result.passed))
		for step in result.steps:
			var row := _timeline.create_item(root)
			_cell(row, 0, "%d. %s" % [step.index, _label(step.label)])
			_cell(row, 1, _describe(step.expected))
			_cell(row, 2, _describe(step.actual, step.differences))
			_cell(row, 3, status if not step.passed else ("Passed" if _english else "Geçti"))
			row.set_custom_color(3, _status_color(step.passed))
			if not step.passed:
				row.set_custom_color(2, _status_color(false))
			if step.index == result.first_failure:
				row.select(0)
				_timeline.scroll_to_item(row)
	_heading.tooltip_text = _heading.text


func _first_diff(result: Dictionary) -> String:
	if result.first_failure < 1:
		return result.get("error", "invalid_report")
	var step: Dictionary = result.steps[result.first_failure - 1]
	var prefix := ("First failure at step %d" if _english else "İlk hata, adım %d") % step.index
	for key in step.differences:
		if key in step.expected:
			return "%s  ·  %s  %s → %s" % [prefix, _metric(key), JSON.stringify(step.expected[key]), JSON.stringify(step.actual.get(key))]
	return prefix + "  ·  " + result.get("error", "")


func _metric(key: String) -> String:
	return key.capitalize() if _english else METRICS.get(key, key)


func _cell(row: TreeItem, column: int, value: String) -> void:
	row.set_text(column, value)
	row.set_tooltip_text(column, value)
	row.set_autowrap_mode(column, TextServer.AUTOWRAP_WORD_SMART)


func _describe(state: Dictionary, differences: Array = []) -> String:
	var fields := PackedStringArray()
	for key in state:
		var value := JSON.stringify(state[key])
		if state[key] is bool:
			value = ("Yes" if state[key] else "No") if _english else ("Evet" if state[key] else "Hayır")
		var marker := "≠ " if key in differences else ""
		fields.append("%s%s: %s" % [marker, _metric(key), value])
	return "\n".join(fields) if not fields.is_empty() else "—"


func _status_color(ok: bool) -> Color:
	var key := "success_color" if ok else "error_color"
	if has_theme_color(key, "Editor"):
		return get_theme_color(key, "Editor")
	return Color("74dea6") if ok else Color("ff8c89")


func _copy_report() -> void:
	if _selected < 0:
		return
	var id: String = _cases[_selected].id
	if not _results.has(id):
		return
	if not DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		_summary.text = "Clipboard unavailable" if _english else "Pano kullanılamıyor"
		return
	DisplayServer.clipboard_set(JSON.stringify(_results[id], "\t"))
	_summary.text = ("Copied report %s" if _english else "Rapor %s panoya kopyalandı") % id
