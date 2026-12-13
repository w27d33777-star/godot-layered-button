class_name LayeredButton
extends BaseButton

## One native input target. Only Visual moves during feedback.
const UILayerComposer := preload("composer.gd")
const UIMotionPlayer := preload("press_motion.gd")

signal state_applied(state_name: String)
signal tap_sound_requested(event_name: String)

@export_file("*.json") var definition_path: String = ""
@export var semantic_text: String = ""
@export var auto_load_definition: bool = true
@export var locked: bool = false:
	set(value):
		locked = value
		_sync_interaction()
		_update_state()
@export var loading: bool = false:
	set(value):
		loading = value
		_sync_interaction()
		_update_state()

var composer: UILayerComposer
var motion: UIMotionPlayer
var _hovered: bool = false
var _pointer_down: bool = false
var _blocked := false
var _disabled_before_block := false

func _sync_interaction() -> void:
	if locked or loading:
		if not _blocked:
			_disabled_before_block = disabled
		_blocked = true
		disabled = true
		_pointer_down = false
	elif _blocked:
		_blocked = false
		disabled = _disabled_before_block

func _process(_delta: float) -> void:
	# Native disabled has no change signal. This also works without a renderer.
	if locked or loading or composer.definition.is_empty():
		return
	if disabled != (composer.current_state == "disabled"):
		_update_state()

func _cancel_feedback() -> void:
	if _pointer_down:
		_on_button_up()
	_hovered = false
	_update_state()

func _ready() -> void:
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	clip_contents = false
	composer = get_node_or_null("Visual") as UILayerComposer
	if composer == null:
		composer = UILayerComposer.new()
		composer.name = "Visual"
		composer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		composer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(composer)
	motion = get_node_or_null("UIMotion") as UIMotionPlayer
	if motion == null:
		motion = UIMotionPlayer.new()
		motion.name = "UIMotion"
		add_child(motion)
	motion.bind(composer)
	visibility_changed.connect(_cancel_feedback)
	get_window().focus_exited.connect(_cancel_feedback)
	button_down.connect(_on_button_down)
	button_up.connect(_on_button_up)
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	focus_entered.connect(_update_state)
	focus_exited.connect(_update_state)
	toggled.connect(func(_pressed: bool) -> void: _update_state())
	if auto_load_definition and not definition_path.is_empty():
		load_definition(definition_path)
	_update_state()

func load_definition(path: String) -> bool:
	if composer == null:
		push_error("Set definition_path before adding the button, or call load_definition after it is ready.")
		return false
	var loaded := composer.load_definition_file(path)
	if loaded:
		definition_path = path
		_finish_skin()
	return loaded

func apply_definition(data: Dictionary) -> bool:
	if composer == null:
		push_error("Call apply_definition after the button is ready.")
		return false
	var loaded := composer.apply_definition(data)
	if loaded:
		definition_path = ""
		_finish_skin()
	return loaded

func _finish_skin() -> void:
	var hit_size: Array = composer.definition.get("hit_size", [0, 0])
	custom_minimum_size = Vector2(float(hit_size[0]), float(hit_size[1]))
	if not semantic_text.is_empty():
		composer.set_text(semantic_text)
	_update_state()

func set_component_text(value: String) -> void:
	semantic_text = value
	if composer != null:
		composer.set_text(value)

func _on_button_down() -> void:
	if disabled or locked or loading:
		return
	_pointer_down = true
	motion.play_press(true)
	tap_sound_requested.emit(str(composer.definition.get("audio_events", {}).get("press", "tap")))
	_update_state()

func _on_button_up() -> void:
	_pointer_down = false
	motion.play_press(false)
	_update_state()

func _on_mouse_entered() -> void:
	_hovered = true
	_update_state()

func _on_mouse_exited() -> void:
	_hovered = false
	_update_state()

func _update_state() -> void:
	if composer == null:
		return
	var state := "normal"
	if loading:
		state = "loading"
	elif locked:
		state = "locked"
	elif disabled:
		state = "disabled"
	elif _pointer_down:
		state = "pressed"
	elif toggle_mode and button_pressed:
		state = "selected"
	elif has_focus():
		state = "focused"
	elif _hovered:
		state = "hover"
	composer.apply_state(state)
	state_applied.emit(state)
