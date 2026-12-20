extends Event
 
var zoom: float = 1

func get_id() -> StringName:
	return &"psych_camera_zoom"

func get_description() -> StringName:
	return &"Simplified version of a camera zoom with CLASSIC easing."

func get_category() -> StringName:
	return &'Camera'

func do(scene: Node) -> void:
	if scene is BasicSong:
		if scene.camera:
			scene.camera.target_zoom = Vector2.ONE * zoom

func seek(seek_time: float, scene: Node) -> void:
	do(scene)
