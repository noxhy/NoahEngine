extends Event

var amount: int
var duration: String = "4s"

func get_id() -> StringName:
	return &"camera_shake"

func get_icon() -> Texture:
	return load("res://addons/at-icons/animation/video_camera.svg")

func get_description() -> StringName:
	return &"Shakes the camera."

func get_category() -> StringName:
	return &'Camera'

func do(scene: Node) -> void:
	if scene is BasicSong:
		var dur: float = NoahTools.string_to_time(duration) / scene.playstate.song_speed
		if scene.camera and scene.playstate and should_do(dur):
			scene.camera.shake(amount, dur)

func seek(seek_time: float, scene: Node) -> void:
	# TODO - figure out how to translate this to a seek
	pass
