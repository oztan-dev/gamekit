extends Control
const Post = preload("res://demo/post.gd")
const Storage = preload("res://demo/storage.gd")
const INK := Color("102238")
const CREAM := Color("ffefcd")
const MINT := Color("83e0c1")
const GOLD := Color("ffbc65")
const DIM := Color("a2bacc")
var game := Post.new(Storage.new())
var board := Control.new()
var action: Button
var replay: Button
var cut := CheckButton.new()
var notice := "Pack three letters for the next crossing."
var elapsed := 0.0
var voyage := 0.0

func _ready() -> void:
	add_child(board)
	board.size = Vector2(1080, 620)
	board.draw.connect(_paint)
	resized.connect(_fit)
	_fit()
	action = _button("", 710, 316, 300, 60, MINT, _act)
	replay = _button("Repeat receipt", 710, 394, 146, 44, DIM, _event.bind("repeat"))
	_button("Reload save", 864, 394, 146, 44, DIM, _event.bind("restart"))
	cut.text = "Interrupt after payout"
	cut.position = Vector2(710, 454)
	cut.size = Vector2(300, 42)
	cut.add_theme_font_size_override("font_size", 17)
	board.add_child(cut)
	_refresh()
	action.grab_focus()

func _fit() -> void:
	board.scale = Vector2.ONE * minf(size.x / 1080.0, size.y / 620.0)
	board.position = (size - board.size * board.scale) * 0.5
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("091727"))

func _button(title: String, x: int, y: int, w: int, h: int, color: Color, cb: Callable) -> Button:
	var button := Button.new()
	button.position = Vector2(x, y)
	button.size = Vector2(w, h)
	button.text = title
	button.add_theme_font_size_override("font_size", 20 if w > 200 else 15)
	for mode in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(12)
		style.bg_color = color
		match mode:
			"hover": style.bg_color = color.lightened(0.2)
			"pressed": style.bg_color = color.darkened(0.15)
			"disabled": style.bg_color = color.darkened(0.6)
			"focus":
				style.draw_center = false
				style.set_border_width_all(2)
				style.border_color = CREAM
		button.add_theme_stylebox_override(mode, style)
	for key in ["font_color", "font_pressed_color", "font_hover_color", "font_focus_color"]:
		button.add_theme_color_override(key, INK)
	button.pressed.connect(cb)
	board.add_child(button)
	return button

func _act() -> void:
	if game.error or game.state.pending:
		_event("restart")
	else:
		_event("send" if game.state.parcels == 3 else "collect")

func _event(kind: String) -> void:
	var record := game.apply_event({"type": kind, "interrupt": cut.button_pressed})
	match kind:
		"restart": notice = "Receipt recovered. Paid once." if record.duplicate else "Save reloaded."
		"repeat": notice = "Duplicate ignored. Your coins are unchanged."
		"collect": notice = "Ready to sail!" if record.parcels == 3 else "Letter packed."
		"send":
			voyage = 1.0
			notice = "Delivery complete. +20 coins."
	_refresh()

func _refresh() -> void:
	var blocked: bool = game.error or game.state.get("pending", false)
	action.text = "Reload to recover" if blocked else ("Send boat   +20" if game.state.parcels == 3 else "Pack a letter")
	replay.disabled = blocked or game.state.deliveries == 0
	cut.disabled = blocked
	if game.error:
		notice = "Save unavailable. Check storage and reload."
	elif blocked:
		notice = "Interrupted after payout. Reload to resume."

func _process(delta: float) -> void:
	elapsed += delta
	voyage = maxf(0.0, voyage - delta * 0.6)
	board.queue_redraw()

func _label(x: int, y: int, title: String, font_size: int, color: Color) -> void:
	board.draw_string(ThemeDB.fallback_font, Vector2(x, y), title, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)

func _rect(x: float, y: float, w: float, h: float, color: Color) -> void:
	board.draw_rect(Rect2(x, y, w, h), color)

func _poly(points: Array, color: Color) -> void:
	board.draw_colored_polygon(PackedVector2Array(points), color)

func _paint() -> void:
	_rect(0, 0, 1080, 620, INK)
	_label(46, 58, "LANTERN POST", 30, CREAM)
	_label(713, 54, "OZTAN    /    GAMEKIT      •      01", 17, MINT)
	for i in 68:
		_rect(46, 90 + i * 4, 610, 4, Color("293963").lerp(Color("e58476"), i / 67.0))
	for i in 38:
		board.draw_circle(Vector2(66 + (i * 179) % 563, 110 + (i * 137) % 146), 1.0 + i % 2, CREAM)
	board.draw_circle(Vector2(476, 224), 70, Color("ffce8322"))
	board.draw_circle(Vector2(476, 224), 50, Color("ffdda0"))
	_poly([Vector2(46, 318), Vector2(126, 268), Vector2(201, 324), Vector2(281, 302),
		Vector2(380, 347), Vector2(531, 306), Vector2(598, 261), Vector2(656, 304),
		Vector2(656, 362), Vector2(46, 362)], Color("484670"))
	_rect(46, 362, 610, 154, Color("21556c"))
	for i in 59:
		var row := 368 + (i * 29) % 141
		var start := 51 + (i * 191) % 545 + 4 * sin(elapsed + i)
		_rect(start, row, 10 + i % 39, 3, GOLD if absf(start - 466) < 34 else Color("417e8c"))
	# Signal tower and harbour.
	_poly([Vector2(46, 332), Vector2(159, 319), Vector2(274, 364), Vector2(304, 405), Vector2(46, 405)], INK)
	_poly([Vector2(127, 334), Vector2(145, 204), Vector2(187, 204), Vector2(205, 334)], CREAM)
	for y in [228, 282]:
		_rect(144, y, 44, 19, Color("db6755"))
	_rect(133, 199, 66, 12, INK)
	_rect(144, 166, 44, 33, INK)
	_rect(150, 172, 32, 21, GOLD)
	_poly([Vector2(133, 166), Vector2(166, 139), Vector2(199, 166)], INK)
	board.draw_circle(Vector2(166, 183), 37 + 3 * sin(elapsed), Color("ffbd592c"))
	var x := 339 + 181 * sin(voyage * PI)
	var y := 432 + 3 * sin(elapsed * 2)
	_rect(x, y - 87, 5, 92, INK)
	_poly([Vector2(x + 8, y - 83), Vector2(x + 63, y - 12), Vector2(x + 8, y - 12)], CREAM)
	_poly([Vector2(x - 6, y - 66), Vector2(x - 42, y - 12), Vector2(x - 6, y - 12)], GOLD)
	_poly([Vector2(x - 63, y), Vector2(x + 75, y), Vector2(x + 46, y + 26), Vector2(x - 43, y + 26)], INK)
	_rect(x - 61, y, 134, 5, MINT)
	_rect(680, 90, 360, 426, Color("18334c"))
	_label(710, 132, "WALLET", 15, DIM)
	_label(895, 132, "SENT", 15, DIM)
	_label(710, 182, str(game.state.get("balance", 0)), 40, GOLD)
	_label(895, 182, str(game.state.deliveries), 40, CREAM)
	_label(710, 228, "MAILBAG     %d / 3" % game.state.parcels, 16, DIM)
	for i in 3:
		var sx := 710 + 104 * i
		_rect(sx, 246, 90, 48, MINT if i < game.state.parcels else Color("30526b"))
		board.draw_polyline(PackedVector2Array([Vector2(sx, 246), Vector2(sx + 45, 275), Vector2(sx + 90, 246)]), INK, 3)
	_label(46, 568, notice, 20, CREAM)
	_label(710, 568, "LOCAL SAVE    /    V%d" % game.state.schema, 16, MINT)
