extends Event

func get_id() -> StringName:
	return id

func get_icon() -> Texture:
	return DEFAULT_TEXTURE

func get_description() -> StringName:
	return &"No description."

func get_category() -> StringName:
	return &'Unsorted'

func do(scene: Node) -> void:
	pass

func seek(seek_time: float, scene: Node) -> void:
	pass
