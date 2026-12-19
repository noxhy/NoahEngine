@icon("res://addons/at-icons/node/file_note.svg")
extends Resource
class_name SongMetadata
## The metadata for a SongMetadata. Contains all necessary files for a song to be loaded via playstate

#@export_category("SongMetadata Data")
## Path to the Vocal tracks of the song. The order of vocals do matter and correspond to a given strumline via [member StrumManager.id]
@export_file("*.ogg", "*.mp3", "*.wav") var vocals: Array[String] = []
## Path to the instrumental of the song
@export_file("*.ogg", "*.mp3", "*.wav") var instrumental: String
## Time changes of the song. Time changes are stored as a [Vector3], [code]x[/code] is [b]tempo[/b], [code]y[/code] is [b]numerator[/b], [code]z[/code] is [b]denominator[/b]
@export var time_changes: Dictionary[float, Vector3] = {0: Vector3(60, 4, 4)}
## The path to the default scene containing the playstate to play.
@export_file("*.tscn") var scene: String

## The charts for this song by difficulty.
@export var difficulties: Dictionary[StringName, SongDifficultyData]

## Optional filepath to a an Events Resource.
## These events will be loaded regardless of difficulty
@export_file('*.tres','*.res') var events: String

## Ordered array of [Strumline]s.
@export var strumlines: Array

@export_category("Display Config")

## The display name for the SongMetadata
@export var title: StringName
## The displayed artist for this SongMetadata
@export var artist: StringName
## The displayed charter for this SongMetadata
@export var charter: StringName

func _to_string() -> String:
	return str("SongMetadata(title: %s)" % title)
