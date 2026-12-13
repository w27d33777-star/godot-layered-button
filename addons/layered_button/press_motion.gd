extends Node

const UILayerComposer := preload("composer.gd")
const UILayerShape := preload("shape.gd")

signal motion_started(name: String)
signal motion_finished(name: String)

var composer: UILayerComposer
var _active: Dictionary = {}
var _press_origins: Dictionary = {}
@export var reduced_motion := false

func bind(target: UILayerComposer) -> void:
	composer = target
	if composer != null:
		composer.resized.connect(_refresh_component_pivot)
		_refresh_component_pivot()

func play(name: String, definition: Dictionary, layer_id: String = "") -> void:
	if composer == null:
		return
	var target: Control = composer if layer_id.is_empty() else composer.layer(layer_id)
	if target == null:
		return
	if _active.has(layer_id):
		var old := _active[layer_id] as Tween
		if old != null and old.is_valid():
			old.kill()
	var tween := create_tween().set_ignore_time_scale(true)
	_active[layer_id] = tween
	var duration := 0.001 if reduced_motion else maxf(0.001, float(definition.get("duration", 0.12)))
	var transition := _transition(String(definition.get("transition", "quad")))
	var ease := _ease(String(definition.get("ease", "out")))
	if definition.has("scale"):
		var target_scale := UILayerShape._to_vec2(definition.scale, Vector2.ONE)
		tween.parallel().tween_property(target, "scale", target_scale, duration).set_trans(transition).set_ease(ease)
	if definition.has("position"):
		var target_position := UILayerShape._to_vec2(definition.position, target.position)
		tween.parallel().tween_property(target, "position", target_position, duration).set_trans(transition).set_ease(ease)
	if definition.has("rotation"):
		tween.parallel().tween_property(target, "rotation_degrees", float(definition.rotation), duration).set_trans(transition).set_ease(ease)
	if definition.has("opacity"):
		tween.parallel().tween_property(target, "modulate:a", float(definition.opacity), duration).set_trans(transition).set_ease(ease)
	if definition.has("tint"):
		tween.parallel().tween_property(target, "modulate", UILayerShape._to_color(definition.tint, Color.WHITE), duration)
	if not definition.has("scale") and not definition.has("position") and not definition.has("rotation") and not definition.has("opacity") and not definition.has("tint"):
		tween.tween_interval(duration)
	motion_started.emit(name)
	tween.finished.connect(func() -> void:
		_active.erase(layer_id)
		motion_finished.emit(name))

func play_press(down: bool, layer_id: String = "") -> void:
	if composer == null:
		return
	var action := "press" if down else "release"
	var spec := {"scale": [0.96, 0.96], "offset": [0,3], "duration": 0.055} if down else {"scale": [1,1], "offset": [0,0], "duration": 0.13, "transition": "back"}
	spec.merge(composer.definition.get("motions", {}).get(action, {}), true)
	var selected := str(spec.get("layer_id", layer_id))
	if not selected.is_empty() and composer.layer(selected) == null:
		return
	if down and not _press_origins.has(selected):
		_press_origins[selected] = Vector2.ZERO if selected.is_empty() else composer.layer(selected).position
	var origin: Vector2 = _press_origins.get(selected, Vector2.ZERO)
	if not down:
		_press_origins.erase(selected)
	if not spec.has("position"):
		spec.position = origin + UILayerShape._to_vec2(spec.offset, Vector2.ZERO)
	play(action, spec, selected)

func _refresh_component_pivot() -> void:
	if composer != null:
		composer.pivot_offset = composer.size * 0.5

func _transition(value: String) -> Tween.TransitionType:
	match value:
		"back": return Tween.TRANS_BACK
		"elastic": return Tween.TRANS_ELASTIC
		"sine": return Tween.TRANS_SINE
		"cubic": return Tween.TRANS_CUBIC
		_: return Tween.TRANS_QUAD

func _ease(value: String) -> Tween.EaseType:
	match value:
		"in": return Tween.EASE_IN
		"in_out": return Tween.EASE_IN_OUT
		_: return Tween.EASE_OUT
