extends Event

var group: StringName
var prefix: StringName

func get_id() -> StringName:
	return &"set_prefix"

func get_description() -> StringName:
	return &"Sets the animation prefix of a character group."

func get_category() -> StringName:
	return &'Character'

func do(scene: Node) -> void:
	scene.get_tree().set_group(group, &"animation_prefix", prefix)

func seek(seek_time: float, scene: Node) -> void:
	do(scene)
