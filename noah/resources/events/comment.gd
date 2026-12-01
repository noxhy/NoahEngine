extends Event
class_name CommentEvent

var comment: String

func get_id() -> StringName:
	return &"comment"

func get_icon() -> Texture:
	return load("res://addons/at-icons/node/speech_bubble_ellipsis.svg")

func get_description() -> StringName:
	return &"Doesnt do anything. Useful for simple custom events."
