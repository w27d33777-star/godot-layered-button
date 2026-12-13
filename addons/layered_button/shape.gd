extends Control

## Lightweight procedural/vector layer used by UI Layer Composer.
## Complex art can stay in independent TextureRect layers.

var shape_kind: String = "rounded_rect"
var fill_color: Color = Color.WHITE
var outline_color: Color = Color.TRANSPARENT
var outline_width: float = 0.0
var corner_radius: float = 0.0
var polygon_points: PackedVector2Array = PackedVector2Array()
var gradient_colors: PackedColorArray = PackedColorArray()
var shadow_color: Color = Color.TRANSPARENT
var shadow_size: int = 0
var shadow_offset: Vector2 = Vector2.ZERO

func configure(spec: Dictionary) -> void:
	shape_kind = String(spec.get("shape", spec.get("kind", "rounded_rect")))
	fill_color = _to_color(spec.get("color", "#ffffff"), Color.WHITE)
	outline_color = _to_color(spec.get("outline_color", "#00000000"), Color.TRANSPARENT)
	outline_width = float(spec.get("outline_width", 0.0))
	corner_radius = float(spec.get("corner_radius", 0.0))
	shadow_color = _to_color(spec.get("shadow_color", "#00000000"), Color.TRANSPARENT)
	shadow_size = int(spec.get("shadow_size", 0))
	shadow_offset = _to_vec2(spec.get("shadow_offset", [0.0, 0.0]), Vector2.ZERO)
	gradient_colors = PackedColorArray()
	for raw_color: Variant in spec.get("gradient_colors", []):
		gradient_colors.append(_to_color(raw_color, fill_color))
	polygon_points = PackedVector2Array()
	for raw_point: Variant in spec.get("points", []):
		polygon_points.append(_to_vec2(raw_point, Vector2.ZERO))
	queue_redraw()

func _draw() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	match shape_kind:
		"circle", "ellipse":
			_draw_ellipse()
		"polygon", "path":
			_draw_polygon_layer()
		_:
			_draw_style_box()

func _draw_style_box() -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = fill_color
	box.border_color = outline_color
	var border := maxi(0, int(round(outline_width)))
	box.set_border_width_all(border)
	var radius := int(round(corner_radius))
	if shape_kind == "capsule":
		radius = int(round(minf(size.x, size.y) * 0.5))
	box.corner_radius_top_left = radius
	box.corner_radius_top_right = radius
	box.corner_radius_bottom_left = radius
	box.corner_radius_bottom_right = radius
	box.corner_detail = 16
	box.shadow_color = shadow_color
	box.shadow_size = shadow_size
	box.shadow_offset = shadow_offset
	if gradient_colors.size() >= 2:
		_draw_gradient_rect(radius)
		box.draw_center = false
	draw_style_box(box, Rect2(Vector2.ZERO, size))

func _draw_gradient_rect(corner: float) -> void:
	# Interpolate vertex colors on the actual outline, without a rectangular texture.
	var gradient := Gradient.new()
	gradient.colors = gradient_colors
	var radius := minf(corner, minf(size.x, size.y) * 0.5)
	var centers := [Vector2(size.x - radius, radius), size - Vector2.ONE * radius,
		Vector2(radius, size.y - radius), Vector2.ONE * radius]
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	for quadrant in 4:
		for step in 13:
			var angle := (quadrant - 1.0 + step / 12.0) * PI * 0.5
			var point: Vector2 = centers[quadrant] + Vector2.from_angle(angle) * radius
			if points.size() > 0 and points[-1].distance_squared_to(point) < 0.00001:
				continue
			points.append(point)
			colors.append(gradient.sample(point.y / size.y))
	if points.size() > 3 and points[0].distance_squared_to(points[-1]) < 0.00001:
		points.resize(points.size() - 1)
		colors.resize(colors.size() - 1)
	draw_polygon(points, colors)

func _draw_ellipse() -> void:
	var points := PackedVector2Array()
	var center := size * 0.5
	var radius := size * 0.5
	for index: int in 48:
		var angle := TAU * float(index) / 48.0
		points.append(center + Vector2(cos(angle) * radius.x, sin(angle) * radius.y))
	draw_colored_polygon(points, fill_color)
	if outline_width > 0.0 and outline_color.a > 0.0:
		points.append(points[0])
		draw_polyline(points, outline_color, outline_width, true)

func _draw_polygon_layer() -> void:
	if polygon_points.size() < 3:
		return
	var resolved := PackedVector2Array()
	var normalized := true
	for point: Vector2 in polygon_points:
		if point.x > 1.0 or point.y > 1.0:
			normalized = false
			break
	for point: Vector2 in polygon_points:
		resolved.append(point * size if normalized else point)
	draw_colored_polygon(resolved, fill_color)
	if outline_width > 0.0 and outline_color.a > 0.0:
		resolved.append(resolved[0])
		draw_polyline(resolved, outline_color, outline_width, true)

static func _to_color(value: Variant, fallback: Color) -> Color:
	if value is Color:
		return value
	if value is String and Color.html_is_valid(String(value)):
		return Color(String(value))
	if value is Array and value.size() >= 3:
		return Color(float(value[0]), float(value[1]), float(value[2]), float(value[3]) if value.size() > 3 else 1.0)
	return fallback

static func _to_vec2(value: Variant, fallback: Vector2) -> Vector2:
	if value is Vector2:
		return value
	if value is Array and value.size() >= 2:
		return Vector2(float(value[0]), float(value[1]))
	if value is Dictionary:
		return Vector2(float(value.get("x", fallback.x)), float(value.get("y", fallback.y)))
	return fallback
