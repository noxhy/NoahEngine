extends Event

var zoom: float = 1
var duration: String = "4s"
var easing: String = "classic"

func get_id() -> StringName:
	return &"camera_zoom"

func get_icon() -> Texture:
	return load("res://addons/at-icons/animation/security_camera.svg")

func get_description() -> StringName:
	return &"Sets or eases the camera's zoom."

func get_category() -> StringName:
	return &'Camera'

func do(scene: Node) -> void:
	if scene is BasicSong:
		if scene.camera:
			var new_zoom: Vector2 = Vector2.ONE * zoom
			var zoom_time: float = NoahTools.string_to_time(duration) / scene.playstate.song_speed
			if !should_do(zoom_time):
				seek(GameManager.song_position, scene)
			
			if easing.to_lower() == "classic":
				scene.camera.target_zoom = new_zoom
			else:
				scene.camera.tween_zoom(new_zoom, zoom_time, easing)

func seek(seek_time: float, scene: Node) -> void:
	if scene is BasicSong:
		if scene.camera:
			var delta: float = seek_time - time
			if delta >= 0:
				var new_zoom: Vector2 = Vector2.ONE * zoom
				scene.camera.target_zoom = new_zoom
				scene.camera.set_zoom(new_zoom)
