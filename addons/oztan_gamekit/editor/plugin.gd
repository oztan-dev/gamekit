@tool
extends EditorPlugin

const GameKitPanel := preload("res://addons/oztan_gamekit/editor/panel.gd")

var _panel: Control


func _enter_tree() -> void:
	_panel = GameKitPanel.new(EditorInterface.get_editor_scale())
	add_control_to_bottom_panel(_panel, "OZTAN GameKit")


func _exit_tree() -> void:
	remove_control_from_bottom_panel(_panel)
	_panel.queue_free()
	_panel = null
