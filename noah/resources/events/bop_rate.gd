extends Event

var step_rate: int = 16

func get_id() -> StringName:
	return &"bop_rate"

func get_description() -> StringName:
	return &"How often (in steps) the camera should bump."

func get_category() -> StringName:
	return &'UI'

func do(scene: Node) -> void:
	if scene is BasicSong:
		scene.bop_rate = step_rate

func seek(seek_time: float, scene: Node) -> void:
	do(scene)
