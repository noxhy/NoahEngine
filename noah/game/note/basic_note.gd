extends Note
## This note type is better for performance however the sustain isn't friendly
## for modcharts.
class_name BasicNote

const PIXELS_PER_SECOND: int = 450
const BACKUP_HOLD_TEXTURE: Texture2D = preload("uid://ds5jlynhtryxg")

@onready var note: Node = get_node_or_null(^"%Note")
@onready var tail: Node = get_node_or_null(^"%Tail")
@onready var end: Node = get_node_or_null(^"%End")

## Callable for updating how the note handles its position and note length.
var update_callable: Callable
var start_length: float = 0.0
var time_difference: float = INF
var on_screen: bool = false
var holding: bool = false

## If the note should not make the character "sing"
var no_animation: bool = false
var damage_mult: float = 1.0
var health_mult: float = 1.0
var anim_prefix: String = ''
var splash_animation: StringName = &""
## Whether the note should provide score when hit
var scoreable: bool = true
## If true, this note should be avoided from being hit
var mine: bool = false
## If the note was hit already
var hit: bool = false
## If the note was regrabbed after letting go
var regrabbed: bool = false
## id of the note. By default is set to its parent [StrumManager]
var id: int = 0

# Applying Note Skin
func _ready() -> void:
	note.sprite_frames = note_skin.notes_texture
	
	var tail_animation: StringName = animation + &"_tail"
	if tail:
		tail.texture = note_skin.notes_texture.get_frame_texture(tail_animation, 0)
		if !tail.texture:
			tail.texture = BACKUP_HOLD_TEXTURE
			printerr("(BasicNote (lane: %s)): could not find sustain animation (%s). Using fallback texture" % [lane, tail_animation])
	
	var end_animation: StringName = animation + &"_end"
	if end:
		end.texture = note_skin.notes_texture.get_frame_texture(end_animation, 0)
		if end.texture:
			end.size = end.texture.get_size()
		else:
			printerr("(BasicNote (lane: %s)): Could not find end animation (%s)." % [lane, tail_animation])
	
	note.offsets = note_skin.offsets
	note.play(animation)
	
	if note_skin.pixel_texture: 
		note.texture_filter = TEXTURE_FILTER_NEAREST
		tail.texture_filter = TEXTURE_FILTER_NEAREST
	
	note.scale = Vector2.ONE * note_skin.notes_scale
	
	if tail:
		tail.scale = Vector2.ONE * note_skin.notes_scale
		if tail.texture:
			tail.position.x = tail.texture.get_height() / 2.0 * tail.scale.x
		
		tail.modulate.a = note_skin.sustain_opacity
	
	if end:
		end.scale.x = note_skin.notes_scale
	
	load_basic_type()

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	time_difference = time - GameManager.song_position
	update()


func update() -> void:
	if update_callable:
		update_callable.call()
		return
	else:
		default_update()


func default_update() -> void:
	if !holding:
		position.y = PIXELS_PER_SECOND * time_difference * scroll_speed * scroll
		var grid_scaler: float = PIXELS_PER_SECOND * GameManager.conductor.seconds_per_beat
		grid_size.y = grid_scaler
	else:
		position.y = 0
	
	if length > 0:
		var line_length: float = length * scroll_speed * grid_size.y
		tail.visible = true
		tail.scale.x = scroll
		tail.size.x = line_length
		end.position.x = line_length
	else:
		tail.visible = false


func load_basic_type() -> void:
	match note_type:
		"no_animation":
			no_animation = true
		"alt_prefix":
			anim_prefix = 'alt_'


func apply_miss_effect() -> void:
	modulate *= 2
	modulate.a = min(modulate.a / 2, 0.5)
