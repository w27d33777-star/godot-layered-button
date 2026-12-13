extends Control

signal definition_loaded(component_id: String)
signal state_changed(state_name: String)
signal build_failed(message: String)

const SUPPORTED_SCHEMA_MAJOR := 2
const UILayerShape := preload("shape.gd")

var definition: Dictionary = {}
var current_state: String = "normal"
var layers: Dictionary = {}
var _base_specs: Dictionary = {}
var _ordered_ids: Array[String] = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = false

func load_definition_file(path: String) -> bool:
	if not path.begins_with("res://") or not FileAccess.file_exists(path):
		return _fail("Definition not found: %s" % path)
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return _fail("Definition could not be opened: %s" % path)
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		return _fail("Definition is not a JSON object: %s" % path)
	return apply_definition(parsed as Dictionary)

func apply_definition(data: Dictionary) -> bool:
	var validation := validate_definition(data)
	if not bool(validation.ok):
		return _fail(String(validation.error))
	definition = data.duplicate(true)
	_rebuild_layers()
	apply_state(String(definition.get("default_state", "normal")))
	definition_loaded.emit(String(definition.get("component_id", "unnamed")))
	return true

func validate_definition(data: Dictionary) -> Dictionary:
	var schema_version := String(data.get("schema_version", ""))
	if schema_version.is_empty() or int(schema_version.get_slice(".", 0)) != SUPPORTED_SCHEMA_MAJOR:
		return {"ok": false, "error": "Unsupported schema_version: %s" % schema_version}
	if String(data.get("component_id", "")).is_empty():
		return {"ok": false, "error": "component_id is required"}
	if not data.get("layers") is Array or not data.get("states") is Dictionary or String(data.get("component_type", "")).is_empty():
		return {"ok": false, "error": "component_type, layers array and states object are required"}
	var hit: Variant = data.get("hit_size", [0, 0])
	if not hit is Array or hit.size() != 2 or not _numbers(hit) or hit[0] < 0 or hit[1] < 0:
		return {"ok": false, "error": "invalid hit_size"}
	var ids: Dictionary = {}
	for raw_layer: Variant in data.layers:
		if not raw_layer is Dictionary:
			return {"ok": false, "error": "every layer must be an object"}
		var layer_id := String(raw_layer.get("id", ""))
		if layer_id.is_empty():
			return {"ok": false, "error": "every layer requires an id"}
		if ids.has(layer_id):
			return {"ok": false, "error": "duplicate layer id: %s" % layer_id}
		if raw_layer.get("kind") not in ["shape", "group", "texture", "icon", "decoration", "text"]:
			return {"ok": false, "error": "unsupported layer kind: %s" % layer_id}
		if not _valid_properties(raw_layer):
			return {"ok": false, "error": "invalid layer properties: %s" % layer_id}
		ids[layer_id] = String(raw_layer.get("parent_id", ""))
	for raw_layer: Variant in data.layers:
		var parent_id := String(raw_layer.get("parent_id", ""))
		var seen := {}
		while not parent_id.is_empty():
			if not ids.has(parent_id):
				return {"ok": false, "error": "unknown parent_id %s" % parent_id}
			if seen.has(parent_id):
				return {"ok": false, "error": "parent cycle at %s" % parent_id}
			seen[parent_id] = true
			parent_id = ids[parent_id]
	for state: Variant in data.states.values():
		if not state is Dictionary:
			return {"ok": false, "error": "state must be an object"}
		for key: Variant in state:
			if not ids.has(key) or not state[key] is Dictionary or not _valid_properties(state[key]):
				return {"ok": false, "error": "invalid state layer %s" % key}
	return {"ok": true, "error": ""}

func _numbers(items: Array) -> bool:
	for item: Variant in items:
		if not (item is float or item is int):
			return false
	return true

func _valid_properties(spec: Dictionary) -> bool:
	for key: String in ["anchors", "offsets", "position", "size", "pivot", "scale"]:
		var count := 4 if key in ["anchors", "offsets"] else 2
		if spec.has(key) and (not spec[key] is Array or spec[key].size() != count or not _numbers(spec[key])):
			return false
	if spec.has("font") or spec.has("shader"):
		return false
	if spec.has("resource"):
		var path := str(spec.resource)
		return path.begins_with("res://") and ResourceLoader.exists(path, "Texture2D") and load(path) is Texture2D
	return true

func _rebuild_layers() -> void:
	for child: Node in get_children():
		child.free()
	layers.clear()
	_base_specs.clear()
	_ordered_ids.clear()
	var pending: Array = (definition.get("layers", []) as Array).duplicate(true)
	var guard := pending.size() + 1
	while not pending.is_empty() and guard > 0:
		guard -= 1
		var next_pending: Array = []
		for raw_spec: Variant in pending:
			var spec := raw_spec as Dictionary
			var parent_id := String(spec.get("parent_id", ""))
			if not parent_id.is_empty() and not layers.has(parent_id):
				next_pending.append(spec)
				continue
			var layer := _create_layer(spec)
			var parent: Node = self if parent_id.is_empty() else layers[parent_id]
			parent.add_child(layer)
			layers[String(spec.id)] = layer
			_base_specs[String(spec.id)] = spec.duplicate(true)
			_ordered_ids.append(String(spec.id))
		pending = next_pending
	if not pending.is_empty():
		_fail("Layer parent cycle detected")

func _create_layer(spec: Dictionary) -> Control:
	var kind := String(spec.get("kind", "shape"))
	var node: Control
	match kind:
		"texture", "icon", "decoration":
			node = _make_texture_layer(spec)
		"text":
			node = _make_text_layer(spec)
		"group":
			node = Control.new()
		_:
			var shape := UILayerShape.new() as UILayerShape
			shape.configure(spec)
			node = shape
	node.name = String(spec.get("id", "Layer")).to_pascal_case()
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_layout(node, spec)
	_apply_common_visual(node, spec)
	return node

static func read_texture(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if path.begins_with("res://") and ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null

func _make_texture_layer(spec: Dictionary) -> TextureRect:
	var node := TextureRect.new()
	var path := String(spec.get("resource", ""))
	node.texture = read_texture(path)
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var modes := {
		"keep": TextureRect.STRETCH_KEEP_ASPECT_CENTERED,
		"cover": TextureRect.STRETCH_KEEP_ASPECT_COVERED,
		"fit": TextureRect.STRETCH_KEEP_ASPECT_CENTERED,
		"scale": TextureRect.STRETCH_SCALE,
		"tile": TextureRect.STRETCH_TILE
	}
	node.stretch_mode = int(modes.get(String(spec.get("stretch", "keep")), TextureRect.STRETCH_KEEP_ASPECT_CENTERED))
	node.flip_h = bool(spec.get("flip_h", false))
	node.flip_v = bool(spec.get("flip_v", false))
	return node

func _make_text_layer(spec: Dictionary) -> Label:
	var node := Label.new()
	node.text = String(spec.get("text", ""))
	node.horizontal_alignment = _horizontal_alignment(String(spec.get("horizontal_alignment", "center")))
	node.vertical_alignment = _vertical_alignment(String(spec.get("vertical_alignment", "center")))
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if bool(spec.get("autowrap", false)) else TextServer.AUTOWRAP_OFF
	node.clip_text = bool(spec.get("ellipsis", true))
	node.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS if node.clip_text else TextServer.OVERRUN_NO_TRIMMING
	node.add_theme_font_size_override("font_size", int(spec.get("font_size", 20)))
	node.add_theme_color_override("font_color", UILayerShape._to_color(spec.get("color", "#ffffff"), Color.WHITE))
	if spec.has("outline_color"):
		node.add_theme_color_override("font_outline_color", UILayerShape._to_color(spec.outline_color, Color.BLACK))
		node.add_theme_constant_override("outline_size", int(spec.get("outline_width", 1)))
	return node

func _apply_layout(node: Control, spec: Dictionary) -> void:
	var anchors: Array = spec.get("anchors", [0.0, 0.0, 1.0, 1.0])
	if anchors.size() >= 4:
		node.anchor_left = float(anchors[0])
		node.anchor_top = float(anchors[1])
		node.anchor_right = float(anchors[2])
		node.anchor_bottom = float(anchors[3])
	var offsets: Array = spec.get("offsets", [0.0, 0.0, 0.0, 0.0])
	if offsets.size() >= 4:
		node.offset_left = float(offsets[0])
		node.offset_top = float(offsets[1])
		node.offset_right = float(offsets[2])
		node.offset_bottom = float(offsets[3])
	if spec.has("position"):
		node.position = UILayerShape._to_vec2(spec.position, node.position)
	if spec.has("size"):
		node.size = UILayerShape._to_vec2(spec.size, node.size)
	node.pivot_offset = UILayerShape._to_vec2(spec.get("pivot", [0.0, 0.0]), Vector2.ZERO)
	node.scale = UILayerShape._to_vec2(spec.get("scale", [1.0, 1.0]), Vector2.ONE)
	node.rotation_degrees = float(spec.get("rotation", 0.0))
	node.z_index = int(spec.get("z_index", 0))
	node.clip_contents = bool(spec.get("clip_children", false))
	node.clip_children = CanvasItem.CLIP_CHILDREN_ONLY if spec.get("mask_children", false) else CanvasItem.CLIP_CHILDREN_DISABLED

func _apply_common_visual(node: Control, values: Dictionary) -> void:
	if values.has("visible"):
		node.visible = bool(values.visible)
	if values.has("modulate"):
		node.modulate = UILayerShape._to_color(values.modulate, node.modulate)
	if values.has("opacity"):
		node.modulate.a = clampf(float(values.opacity), 0.0, 1.0)

func apply_state(state_name: String) -> void:
	if definition.is_empty():
		return
	var states := definition.get("states", {}) as Dictionary
	var previous := states.get(current_state, {}) as Dictionary
	var incoming := states.get(state_name, {}) as Dictionary
	for layer_id: String in _ordered_ids:
		var node := layers[layer_id] as Control
		var base := (_base_specs[layer_id] as Dictionary).duplicate(true)
		var props := incoming.get(layer_id, {}) as Dictionary
		var prior := previous.get(layer_id, {}) as Dictionary
		base.merge(props, true)
		node.visible = true
		node.modulate = Color.WHITE
		_apply_layout(node, base)
		_apply_common_visual(node, base)
		if props.has("resource") or prior.has("resource"):
			if node is TextureRect:
				var path := str(base.get("resource", ""))
				node.set("texture", read_texture(path))
		if node is UILayerShape:
			(node as UILayerShape).configure(base)
		elif node is Label:
			var label := node as Label
			label.text = String(base.get("text", label.text))
			label.add_theme_color_override("font_color", UILayerShape._to_color(base.get("color", "#ffffff"), Color.WHITE))
			label.add_theme_font_size_override("font_size", int(base.get("font_size", 20)))
	current_state = state_name
	state_changed.emit(state_name)

func layer(layer_id: String) -> Control:
	return layers.get(layer_id) as Control

func set_text(text_value: String, layer_id: String = "text") -> bool:
	var target := layer(layer_id) as Label
	if target == null:
		return false
	target.text = text_value
	if _base_specs.has(layer_id):
		(_base_specs[layer_id] as Dictionary)["text"] = text_value
	for spec: Dictionary in definition.layers:
		if spec.id == layer_id:
			spec.text = text_value
			break
	return true

func _horizontal_alignment(value: String) -> HorizontalAlignment:
	match value:
		"left": return HORIZONTAL_ALIGNMENT_LEFT
		"right": return HORIZONTAL_ALIGNMENT_RIGHT
		"fill": return HORIZONTAL_ALIGNMENT_FILL
		_: return HORIZONTAL_ALIGNMENT_CENTER

func _vertical_alignment(value: String) -> VerticalAlignment:
	match value:
		"top": return VERTICAL_ALIGNMENT_TOP
		"bottom": return VERTICAL_ALIGNMENT_BOTTOM
		_: return VERTICAL_ALIGNMENT_CENTER

func _fail(message: String) -> bool:
	push_error(message)
	build_failed.emit(message)
	return false
