@icon("res://addons/at-icons/control/line_graph.svg")
@tool
extends Container
class_name CurveRect
## Container that draws a [Curve] within its boundaries.

## The [Curve] that's being drawn, must have at least 2 pointsd to be drawn.
@export var curve: Curve:
	set(v):
		curve = v
		queue_redraw()
## Visible line thickness, the thickness of the line scales with the viewport.
@export_range(0.1, 10, 0.1, "or_greater") var line_thickness: float = 1:
	set(v):
		line_thickness = v
		queue_redraw()
## Color of the line.
@export var line_color: Color = Color.WHITE:
	set(v):
		line_color = v
		queue_redraw()
## Flips the curve horizontally.
@export var flip_h: bool = false:
	set(v):
		flip_h = v
		queue_redraw()
## Flips the curve vertically.
@export var flip_v: bool = false:
	set(v):
		flip_v = v
		queue_redraw()

var viewport_scaling: float = 1

func _ready() -> void:
	get_viewport().size_changed.connect(queue_redraw)
	var viewport_rect: Vector2 = get_viewport_transform().get_scale()
	viewport_scaling = minf(viewport_rect.x, viewport_rect.y)

func _draw() -> void:
	if curve and curve.point_count > 1:
		var points: PackedVector2Array = []
		for i in curve.bake_resolution:
			var x: float = float(i) / (curve.bake_resolution - 1)
			var point: Vector2 = Vector2(x, (curve.sample(x * curve.get_value_range()) - curve.min_value) / curve.get_value_range())
			
			if flip_h:
				point.x = (1 - point.x) * size.x
			else:
				point.x *= size.x
			
			if flip_v:
				point.y *= size.y
			else:
				point.y = (1 - point.y) * size.y
			
			points.append(point)
		
		draw_polyline(points, line_color, line_thickness / viewport_scaling, true)
	
		var start_y = points[0].y
		var end_y = points[points.size() - 1].y
		var line_cola = Color.LIME
		line_cola.a = 0.75
		draw_dashed_line(Vector2(0, end_y), Vector2(size.x, end_y), line_cola, line_thickness / viewport_scaling, 3.0)
		draw_dashed_line(Vector2(0.0, start_y), Vector2(size.x, start_y), line_cola, line_thickness / viewport_scaling, 3.0)
