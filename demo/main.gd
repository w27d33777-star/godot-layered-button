extends Control

const ButtonScript := preload("res://addons/layered_button/layered_button.gd")
const SKINS := ["res://demo/skins/lagoon.json", "res://demo/skins/solar.json"]
const NAMES := ["Lagoon", "Solar"]
const SIZES := [Vector2(190, 60), Vector2(322, 80)]
const INK := Color("#202744")
const SUB := Color("#505e75")
const LONG_TEXT := "Launch a new mission beyond the solar system"

var buttons: Array[ButtonScript] = []
var titles: Array[Label] = []
var count := 0
var last_index := -1
var swapped := false
var long_copy := false
var blocked := false
var counter: Label
var status: Label
var bold: FontVariation

func _ready() -> void:
	bold = FontVariation.new()
	bold.base_font = ThemeDB.fallback_font
	bold.variation_embolden = 0.75
	_label("Layered Button", Rect2(119, 30, 430, 54), 37, INK, true)
	_label("Two skins, two sizes, one button script.", Rect2(122, 83, 480, 24), 16, SUB)
	_label("GODOT    /    4.5", Rect2(729, 48, 213, 40), 16, SUB, true, HORIZONTAL_ALIGNMENT_RIGHT)
	for col in 2:
		var x := 48 + 464 * col
		titles.append(_label("", Rect2(x + 28, 150, 220, 40), 24, INK, true))
		_label("0%d" % (col + 1), Rect2(x + 344, 151, 66, 38), 16, SUB, true, HORIZONTAL_ALIGNMENT_RIGHT)
		for row in 2:
			var index := buttons.size()
			var btn := ButtonScript.new()
			btn.name = "Example%d" % index
			btn.size = SIZES[row]
			btn.position = Vector2(x + 220, [255, 393][row]) - btn.size / 2.0
			btn.semantic_text = _caption(row)
			btn.definition_path = SKINS[col]
			add_child(btn)
			btn.pressed.connect(_activate.bind(index))
			btn.button_down.connect(_show_status.bind(index, "Held"))
			btn.button_up.connect(_show_status.bind(index, "Released"))
			buttons.append(btn)
			var dims := "%d × %d" % [btn.size.x, btn.size.y]
			_label(dims, Rect2(x, [292, 441][row], 440, 24), 15, SUB, false, HORIZONTAL_ALIGNMENT_CENTER)
		titles[col].text = NAMES[col]
	_label("Activations", Rect2(50, 509, 118, 42), 18, INK, true)
	counter = _label("000", Rect2(170, 509, 80, 42), 23, Color("#534bd4"), true)
	status = _label("Click a button or use the keyboard", Rect2(263, 509, 690, 42), 17, SUB, false, HORIZONTAL_ALIGNMENT_RIGHT)
	for item: Array in [[49, "Tab", "Focus"], [202, "Enter", "Activate"], [408, "S", "Swap skins"], [608, "L", "Long text"], [799, "D", "Disable"]]:
		var width := 34 if item[1].length() < 2 else 63
		_label(item[1], Rect2(item[0], 591, width, 34), 15, INK, true, HORIZONTAL_ALIGNMENT_CENTER)
		_label(item[2], Rect2(item[0] + width + 10, 591, 115, 34), 16, SUB)
	print("READY examples=4")

func _caption(row: int) -> String:
	if long_copy:
		return LONG_TEXT
	return "Launch" if row == 0 else "Launch a new mission"

func _activate(index: int) -> void:
	count += 1
	last_index = index
	counter.text = "%03d" % count
	print("ACTIVATE id=%d count=%d" % [index, count])

func _show_status(index: int, action: String) -> void:
	status.text = "%s   /   %s   /   %d × %d" % [action, titles[index >> 1].text, buttons[index].size.x, buttons[index].size.y]
	print("%s id=%d count=%d" % [action, index, count])

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_S:
			swapped = not swapped
			for i in buttons.size():
				var skin := (i >> 1) ^ int(swapped)
				buttons[i].load_definition(SKINS[skin])
				titles[i >> 1].text = NAMES[skin]
			queue_redraw()
			status.text = "Skins swapped"
		KEY_L:
			long_copy = not long_copy
			for i in buttons.size():
				buttons[i].set_component_text(_caption(i % 2))
			status.text = "Long text" if long_copy else "Original text"
		KEY_D:
			blocked = not blocked
			for btn in buttons:
				btn.disabled = blocked
			status.text = "Disabled   /   Press D to enable" if blocked else "Enabled"
		_:
			return
	print("MODE ", status.text, " count=", count)
	get_viewport().set_input_as_handled()

func _label(value: String, box: Rect2, pixels: int, color: Color, heavy := false, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.text = value
	label.position = box.position
	label.size = box.size
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", pixels)
	label.add_theme_color_override("font_color", color)
	if heavy:
		label.add_theme_font_override("font", bold)
	label.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(label)
	return label

func _panel(rect: Rect2, color: Color, border: Color, radius: int) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border
	style.set_corner_radius_all(radius)
	style.set_border_width_all(1)
	draw_style_box(style, rect)

func _draw() -> void:
	draw_rect(Rect2(0, 0, 1000, 660), Color("#f9f9f5"))
	for i in 3:
		var center := Vector2(78, 83 - i * 12)
		var diamond := PackedVector2Array([center + Vector2(-28, 0), center + Vector2(0, -14),
			center + Vector2(28, 0), center + Vector2(0, 14), center + Vector2(-28, 0)])
		draw_colored_polygon(diamond, [Color("#ffad3a"), Color("#faf9f4"), Color("#57e5ca")][i])
		draw_polyline(diamond, INK, 3, true)
	for col in 2:
		var x := 48 + 464 * col
		var cool := (col == 0) != swapped
		var bg := Color("#e0f4ed") if cool else Color("#fff0d7")
		var edge := Color("#b8ded3") if cool else Color("#f0d4ad")
		_panel(Rect2(x, 131, 440, 355), bg, edge, 24)
		for gx in 17:
			for gy in 11:
				draw_circle(Vector2(x + 28 + gx * 24, 205 + gy * 25), 1, edge, true, -1, true)
	draw_line(Vector2(48, 568), Vector2(952, 568), Color("#d6d9db"), 1)
	for x: int in [49, 202, 408, 608, 799]:
		_panel(Rect2(x, 591, 63 if x < 300 else 34, 34), Color.WHITE, Color("#c8cdd5"), 7)
