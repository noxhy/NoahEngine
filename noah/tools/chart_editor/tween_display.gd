@icon("res://addons/at-icons/control/movie_reel.svg")
extends PanelContainer
class_name TweenDisplayContainer

@export var transition: Tween.TransitionType:
	set(v):
		transition = v
		if curve_rect:
			curve_rect.curve = generate_curve()
		
		update_tween()
@export var easing: Tween.EaseType:
	set(v):
		easing = v
		if curve_rect:
			curve_rect.curve = generate_curve()
		
		update_tween()

@onready var curve_rect: CurveRect = $VBoxContainer/MarginContainer/CurveRect
@onready var progress_bar: ProgressBar = $VBoxContainer/MarginContainer2/ProgressBar
@onready var timer: Timer = $Timer

var tween: Tween = create_tween()

## Generates a curve based off [member transition] and [member easing].
func generate_curve() -> Curve:
	var curve: Curve = Curve.new()
	for i in range(curve.bake_resolution + 1):
		var t: float = float(i) / curve.bake_resolution
		var y: float = Tween.interpolate_value(0.0, 1.0, t, 1.0, transition, easing)
		curve.add_point(Vector2(t, y))
		curve.min_value = minf(curve.min_value, y)
		curve.max_value = maxf(curve.max_value, y)
	
	return curve

func update_tween() -> void:
	if !timer:
		return
	
	if tween:
		tween.kill()
	
	timer.start()
	tween = create_tween()
	progress_bar.value = 0
	tween.set_trans(transition)
	tween.set_ease(easing)
	tween.tween_property(progress_bar, "value", 100.0, timer.wait_time - 1)
	tween.set_loops()
