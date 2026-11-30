@icon("res://addons/at-icons/node/chess_knight.svg")
extends Resource
class_name Event

## ID of the event.
var id: StringName
## The time the event played.
var time: float

## Meant to be called for when the even actually plays in game.
func do(scene: Node) -> void:
	pass

## Predicts what the event will do at the given time.
func seek(seek_time: float, scene: Node) -> void:
	pass
