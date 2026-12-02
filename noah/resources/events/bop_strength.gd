extends Event

var camera_strength: float = 0.03
var ui_strength: float = 0.015

#"bop_strength": {
		#"parameters": ["Camera Amount", "UI Amount"],
		#"description": "Strength of the camera bump."
	#},

func get_id() -> StringName:
	return &"bop_strength"

func get_description() -> StringName:
	return &"Offset (in steps) of when the camera should bump."

func get_category() -> StringName:
	return &'UI'

func do(scene: Node) -> void:
	if scene is BasicSong:
		if scene.playstate:
			scene.playstate.camera_bop_strength = Vector2.ONE * camera_strength
			scene.playstate.ui_bop_strength = Vector2.ONE * ui_strength

func seek(seek_time: float, scene: Node) -> void:
	do(scene)
