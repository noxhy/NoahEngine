@icon("res://addons/at-icons/node/chess_knight.svg")
extends Resource
class_name Event
## Base class for event resources.

const DEFAULT_TEXTURE: Texture = preload("res://addons/at-icons/node/help.svg")

## ID of the event.
var id: StringName
## The time the event played.
var time: float
## Display icon for the event.
var icon: Texture: get = get_icon

## Meant to be called for when the even actually plays in game.
func do(scene: Node) -> void:
	pass

## Predicts what the event will do at the given time.
func seek(seek_time: float, scene: Node) -> void:
	pass

## Returns the list of properties for the event and its parents.
## [br][b]Note:[/b] Default properties [member id], [member time], and [member icon] are blacklisted.
func get_parameter_list() -> Array[Dictionary]:
	var output: Array = []
	for property in get_script().get_script_property_list():
		if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			output.append(property.name)
	
	output.erase("id")
	output.erase("time")
	output.erase("icon")
	return output


func get_icon() -> Texture:
	return DEFAULT_TEXTURE
