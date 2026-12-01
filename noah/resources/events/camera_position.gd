extends Event
class_name CameraPositionEvent

var marker_index: int
var duration: String = "0"
var easing: String = "CLASSIC"

func get_id() -> StringName:
	return &"camera_position"

func get_icon() -> Texture:
	return load("res://addons/at-icons/animation/film_camera.svg")

func get_description() -> StringName:
	return &"Moves a camera towards a marker, copying its positon and rotation."
