extends Event

var step_offset: int = 16

func get_id() -> StringName:
	return &"bop_rate_offset"

func get_description() -> StringName:
	return &"Offset (in steps) of when the camera should bump."

func get_category() -> StringName:
	return &'UI'

func do(scene: Node) -> void:
	if scene is BasicSong:
		scene.bop_rate_offset = step_offset

func seek(seek_time: float, scene: Node) -> void:
	do(scene)
