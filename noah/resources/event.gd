@icon("res://addons/at-icons/node/chess_knight.svg")
extends Resource
class_name Event
## Base class for event resources.
## Parameters are used and set in the natural order of declaration.

## Default texture for events.
const DEFAULT_TEXTURE: Texture = preload("res://addons/at-icons/node/help.svg")
## Properties that won't be included in [method get_parameter_list].
const BLACKLIST: PackedStringArray = ["id", "description", "time", "icon", "category"]
## Time leniency for [method should_do].
const EPSLION: float = 0.0001

## ID of the event.
var id: StringName: get = get_id
## Description of the event.
var description: StringName: get = get_description
## The time the event played.
var time: float
## Display icon for the event.
var icon: Texture: get = get_icon
## Category for the event
var category: StringName: get = get_category

## Meant to be called for when the in game.
func do(scene: Node) -> void:
	pass

## [bool] for whether an event should be done with [func do] or not. This function will check if [member GameManager.song_position] is within an `epsilon' range from the [member time].
func should_do(epsilon: float = GameManager.conductor.seconds_per_step) -> bool:
	return (GameManager.song_position > (time - epsilon) and GameManager.song_position < (time + epsilon))

## Predicts what the event will do at the given time. Meant for use in chart/event editor.
func seek(seek_time: float, scene: Node) -> void:
	pass

## Returns the list of properties for the event and its parents.
## [br][b]Note:[/b] Default properties [member id], [member time], and [member icon] are blacklisted.
func get_parameter_list() -> Array[Dictionary]:
	var output: Array[Dictionary] = []
	for property in get_script().get_script_property_list():
		if !BLACKLIST.has(property.name) and property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			output.append(property)
	
	return output

## Returns if a parameter exists in the event or its parents.
func has_parameter(name: String) -> bool:
	var parameter_list: Array[Dictionary] = get_parameter_list()
	if parameter_list.is_empty():
		return false
	
	for data in parameter_list:
		if data.name == name:
			return true
	
	return false

## The [StringName] ID of the event
func get_id() -> StringName:
	return id

## The [StringName] description of the event.
func get_description() -> StringName:
	return &"No description."

## Returns the icon of the event
func get_icon() -> Texture:
	return DEFAULT_TEXTURE

func _to_string() -> String:
	return str("Event(%s, %s)" % [id, get_parameter_list()])

## The [StringName] category of the event.
func get_category() -> StringName:
	return &"Unsorted"

# TODO: good prints and docs

static var id_registry: Dictionary[StringName, String] = {}

static func replace_id_in_registry_from_event(ev: Event) -> void:
	replace_id_in_registry(ev.id, ev.get_script().get_path())

static func replace_id_in_registry(_id: String, new_path: String) -> void:
	if not id_registry.has(_id):
		print_rich("[color=khaki](Event): id \"%s\" doesnt exist in registry. Adding as new id" % _id)
	
	if not ResourceLoader.exists(new_path):
		printerr("(Event): Cannot replace id \"%s\" as provided path \"%s\" is invalid" % [_id, new_path])
		return
	
	id_registry.set(_id, new_path)

static func add_event_to_registry(ev: Event) -> void:
	if id_registry.has(ev.id):
		print_rich('[color=khaki](Event): Event(%s) was already in registry. Use [b]replace_id_registry[/b] if you are trying to replace an Event.[/color]' % ev.id)
		return
	
	id_registry.set(ev.id, ev.get_script().get_path())

static func add_event_to_registry_from_path(path: String) -> void:
	if not ResourceLoader.exists(path):
		printerr('(Event): No file found at \"%s\"' % path)
		return
	
	var ev = load(path)
	if not NoahTools.is_extending_from_base_script(ev, Event):
		printerr("(Event): file at \"%s\" was not extending Event" % path)
		return
	
	add_event_to_registry(ev.new())
	

static func event_from_id(_id: String) -> Event:
	if not id_registry.has(_id):
		printerr("(Event): there is no event with the id of \"%s\"" % _id)
		return null
	
	return load(id_registry[_id]).new()
