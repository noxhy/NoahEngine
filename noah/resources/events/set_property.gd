extends Event

var node_path: NodePath
var property: StringName
var value: Variant

func get_id() -> StringName:
	return &"set_property"

func get_icon() -> Texture:
	return load("res://addons/at-icons/node/code.svg")

func get_description() -> StringName:
	return &"Sets the property of a node."

func get_category() -> StringName:
	return &'Unsorted'

func do(scene: Node) -> void:
	if scene:
		var node = scene.get_node(node_path)
		if property in node:
			node.set(property, value)

func seek(seek_time: float, scene: Node) -> void:
	do(scene)
