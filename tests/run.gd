extends SceneTree

# Exercise the same scene and callback as F5, through the viewport's GUI path.
const Demo := preload("res://demo/main.gd")
const ButtonScript := preload("res://addons/layered_button/layered_button.gd")
const Scene := preload("res://demo/main.tscn")

var demo: Demo
var passed := 0
var failed := 0
var held := false
var expected := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	demo = Scene.instantiate()
	root.add_child(demo)
	await process_frame
	root.notify_mouse_entered()
	for test: String in ["_structure", "_keyboard", "_pointer", "_blocking", "_skins"]:
		var result: Variant = await call(test)
		if result != true:
			check(false, "%s aborted" % test)
	await create_timer(0.22).timeout
	check(demo.count == expected, "no late callbacks")
	print("RESULT passed=%d failed=%d callbacks=%d expected=%d" % [passed, failed, demo.count, expected])
	demo.queue_free()
	await process_frame
	quit(0 if failed == 0 else 1)

func check(ok: bool, name: String) -> void:
	if ok:
		passed += 1
		print("PASS ", name)
	else:
		failed += 1
		printerr("FAIL ", name)

func _count(label: String, target := -1) -> void:
	if target != -1:
		expected += 1
	check(demo.count == expected and (target == -1 or demo.last_index == target),
		"%s | total %d, expected %d" % [label, demo.count, expected])

func _move(point: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = point
	ev.global_position = point
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	root.push_input(ev, true)

func _mouse(point: Vector2, down: bool) -> void:
	held = down
	var ev := InputEventMouseButton.new()
	ev.position = point
	ev.global_position = point
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = down
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	root.push_input(ev, true)

func _click(point: Vector2) -> void:
	_move(point)
	_mouse(point, true)
	_mouse(point, false)

func _key(code: Key, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = down
	root.push_input(ev, true)

func _tap(code: Key) -> void:
	_key(code, true)
	_key(code, false)

func _structure() -> bool:
	check(demo.buttons.size() == 4, "four native buttons")
	for i in 4:
		var btn := demo.buttons[i]
		var prefix := "example %d / " % i
		var visual := btn.composer
		var label := visual.layer("text") as Label
		var icon := visual.layer("icon") as TextureRect
		var spark := visual.layer("spark") as TextureRect
		check(btn.definition_path == Demo.SKINS[i >> 1] and btn.size == Demo.SIZES[i % 2], prefix + "skin and size")
		check(btn.action_mode == BaseButton.ACTION_MODE_BUTTON_RELEASE and btn.pressed.get_connections().size() == 1, prefix + "one release handler")
		var isolated := visual.mouse_filter == Control.MOUSE_FILTER_IGNORE
		for node: Control in visual.layers.values():
			isolated = isolated and node.mouse_filter == Control.MOUSE_FILTER_IGNORE and not node is BaseButton
		check(isolated and not btn.clip_contents, prefix + "passive visuals")
		check(visual.layer("base") != null and icon.texture != null and spark.texture != null and label != null, prefix + "separate layers loaded")
		check(label.text == ["Launch", "Launch a new mission"][i % 2] and _width(label) <= label.size.x, prefix + "initial caption fits")
		var point := spark.get_global_rect().get_center()
		check(not btn.get_global_rect().has_point(point), prefix + "spark center outside target")
		_click(point)
		_count(prefix + "spark ignored")
	# Put another target behind the overflow to distinguish pass-through from a swallowed event.
	var star := demo.buttons[0].composer.layer("spark").get_global_rect().get_center()
	var probe := Button.new()
	probe.focus_mode = Control.FOCUS_NONE
	probe.position = star - Vector2(4, 4)
	probe.size = Vector2(8, 8)
	probe.toggle_mode = true
	demo.add_child(probe)
	demo.move_child(probe, 0)
	_click(star)
	check(probe.button_pressed and demo.count == 0, "click through the spark reaches a button behind it")
	probe.free()
	return true

func _width(label: Label) -> float:
	return label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x

func _keyboard() -> bool:
	_tap(KEY_TAB)
	var btn := demo.buttons[0]
	check(btn.has_focus() and btn.composer.layer("ring").visible, "Tab shows focus indicator")
	_key(KEY_ENTER, true)
	check(btn.composer.current_state == "pressed", "Enter down shows pressed")
	_count("Enter down")
	_key(KEY_ENTER, false)
	_count("Enter release", 0)
	_tap(KEY_TAB)
	check(demo.buttons[1].has_focus() and not btn.composer.layer("ring").visible, "focus advances and first ring clears")
	_tap(KEY_SPACE)
	_count("Space", 1)
	return true

func _pointer() -> bool:
	var btn := demo.buttons[2]
	var rect := btn.get_global_rect()
	var center := rect.get_center()
	_move(center)
	check(btn.composer.current_state == "hover", "hover")
	_mouse(center, true)
	await create_timer(0.12).timeout
	check(btn.composer.current_state == "pressed" and btn.composer.scale.x < 0.99 and btn.composer.position.y > 1.0, "held visual contracts and moves")
	check(btn.get_global_rect() == rect, "target stays fixed")
	_count("hold")
	_mouse(center, false)
	_count("mouse release", 2)
	await create_timer(0.23).timeout
	check(_resting(btn), "release returns visual to origin")
	_click(Vector2(rect.position.x + 1, center.y))
	_count("inside left edge", 2)
	_click(Vector2(rect.position.x - 1, center.y))
	_count("outside left edge")
	_move(center)
	_mouse(center, true)
	_move(Vector2(500, 260))
	_mouse(Vector2(500, 260), false)
	_count("drag out cancels")
	for i in 10:
		_click(center)
		_count("rapid click %d" % (i + 1), 2)
		await process_frame
	await create_timer(0.22).timeout
	check(_resting(btn) and btn.get_global_rect() == rect, "no drift after rapid clicks")
	return true

func _resting(btn: ButtonScript) -> bool:
	return btn.composer.scale.is_equal_approx(Vector2.ONE) and btn.composer.position.is_zero_approx() and btn.composer.current_state != "pressed"

func _blocking() -> bool:
	var btn := demo.buttons[2]
	var point := btn.get_global_rect().get_center()
	_tap(KEY_D)
	await process_frame
	await process_frame
	check(btn.disabled and btn.composer.current_state == "disabled" and not btn.composer.layer("spark").visible, "disabled visuals")
	_click(point)
	_tap(KEY_ENTER)
	_count("disabled mouse and keyboard")
	_tap(KEY_D)
	_move(point)
	_mouse(point, true)
	btn.disabled = true
	_mouse(point, false)
	_count("disable mid-press")
	btn.disabled = false
	_move(point)
	_mouse(point, true)
	btn.hide()
	_mouse(point, false)
	btn.show()
	_count("hide mid-press")
	await create_timer(0.2).timeout
	check(_resting(btn), "cancelled feedback resets")
	btn.locked = true
	_click(point)
	check(btn.disabled and btn.composer.current_state == "locked", "lock blocks")
	btn.loading = true
	btn.locked = false
	_click(point)
	check(btn.disabled and btn.composer.current_state == "loading", "loading still blocks")
	btn.loading = false
	_count("locked and loading")
	_click(point)
	_count("recovered", 2)
	return true

func _skins() -> bool:
	var btn := demo.buttons[0]
	var before := btn.get_instance_id()
	var texture := (btn.composer.layer("icon") as TextureRect).texture
	_tap(KEY_L)
	_tap(KEY_S)
	await process_frame
	check(btn == demo.buttons[0] and before == btn.get_instance_id() and btn.pressed.get_connections().size() == 1, "swap retains instance and single connection")
	check(btn.definition_path == Demo.SKINS[1] and texture != (btn.composer.layer("icon") as TextureRect).texture, "skin and icon change")
	for i in 4:
		var target := demo.buttons[i]
		var label := target.composer.layer("text") as Label
		check(label.text == Demo.LONG_TEXT and _width(label) > label.size.x and label.clip_text and label.text_overrun_behavior == TextServer.OVERRUN_TRIM_ELLIPSIS and target.size == Demo.SIZES[i % 2], "long text is bounded %d" % i)
		_click(target.get_global_rect().get_center())
		_count("reskinned %d" % i, i)
	_tap(KEY_L)
	_tap(KEY_S)
	btn.set_component_text("开始一次穿越星际的漫长冒险旅程")
	var text := btn.composer.layer("text") as Label
	check(text.text == btn.semantic_text and text.clip_text and btn.size == Demo.SIZES[0], "CJK string retained in a bounded label")
	btn.set_component_text("Go")
	var data := btn.composer.definition.duplicate(true)
	var old_rect := btn.get_global_rect()
	for layer: Dictionary in data.layers:
		match layer.id:
			"base": layer.color = "#aabbcc"
			"spark": layer.visible = false
			"icon": layer.offsets = [20, -20, 54, 14]
			"text": layer.font_size = 17
	check(btn.apply_definition(data), "dictionary skin")
	var visual := btn.composer
	check(visual.layer("base").get("fill_color") == Color("#aabbcc") and not visual.layer("spark").visible and visual.layer("icon").offset_left == 20 and visual.layer("text").get_theme_font_size("font_size") == 17, "independent base, spark, icon and text edits")
	check((visual.layer("text") as Label).text == "Go" and btn.get_global_rect() == old_rect, "short label and target survive changes")
	data.layers.append(data.layers[0])
	check(not visual.validate_definition(data).ok, "reject duplicate layer IDs")
	data.layers.pop_back()
	data.states.hover.icon = {"resource": "res://missing.svg"}
	check(not visual.validate_definition(data).ok, "reject missing state texture")
	data.states.hover.icon = {"resource": "res://demo/main.tscn"}
	check(not visual.validate_definition(data).ok, "reject a non-texture resource")
	data.states.hover.erase("icon")
	data.hit_size = [-1, 56]
	check(not visual.validate_definition(data).ok, "reject negative target size")
	btn.size = Demo.SIZES[1]
	await process_frame
	check(btn.size == Demo.SIZES[1] and visual.size == btn.size and visual.layer("icon").size == Vector2(34, 34), "same instance grows without stretching icon")
	btn.size = Demo.SIZES[0]
	await process_frame
	check(btn.get_global_rect() == old_rect and visual.size == btn.size, "same instance shrinks back")
	_click(old_rect.get_center())
	_count("dictionary skin activates once", 0)
	_move(old_rect.get_center())
	_mouse(old_rect.get_center(), true)
	_tap(KEY_S)
	check(visual.current_state == "pressed" and btn.get_global_rect() == old_rect, "changing skins during hold preserves press and target")
	_count("skin change while held")
	_mouse(old_rect.get_center(), false)
	_count("one release after mid-press skin change", 0)
	return true
