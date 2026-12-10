@icon("uid://bl12tb0xiej71")

extends Node2D
class_name Strum

const PIXELS_PER_SECOND: float = 450

## When this timer is greater than 0, ghost tapping is off.
static var anti_mash_timer: float = 0

var NOTE_PRELOAD: PackedScene = preload("uid://krhxbwnjnr7r")
var MODCHART_NOTE_PRELOAD: PackedScene = preload("uid://bfovtttcq6f32")
var SPLASH_PRELOAD: PackedScene = preload("uid://c23s1pbajtga2")

## Name of the input in the [InputMap]
@export var input: String = ""
## Strum direction name
@export var strum_name: StringName = ""

## Whether the strums are playable by the user
var can_press: bool  = true
## If true, the strums will play themselves
var auto_play: bool  = false
## Spawns a note splash when a note is hit within the [member NoahStats.SICK_RATING_WINDOW]
var can_splash: bool  = false
## Note types that will be skipped over in note prioritization.
@export var ignored_note_types: PackedStringArray = PackedStringArray()
## TODO: finish modchart mode
@export_enum("NORMAL", "MODCHART") var node_type: int : set = set_node_type

func set_node_type(v: int) -> void:
	node_type = v
	match v:
		0:
			note_preload = NOTE_PRELOAD
		1:
			note_preload = MODCHART_NOTE_PRELOAD
	

var note_preload: PackedScene

## The animation states of this strum
enum AnimState {
	## Default status
	IDLE,
	## The strum is pressed when there is no notes
	PRESSED,
	## The strum is pressed and hit a note
	GLOW,
}

var note_skin: NoteSkin
## A multiplier applied to the notes visual movement speed.
var scroll_speed: float = 1.0: set = set_scroll_speed
## A additional multiplier to the notes visual movement speed. Used to invert scroll for downscroll.
var scroll: float = 1.0: set = set_scroll
var song_speed: float = 1.0
## A offset that gets applied to the notes time
var offset: float = 0.0
## The loaded notes for this strum to hit/miss
var note_list: Array[BasicNote] = []

var pressing: bool = false
## The current prioritized note for this strum to hit next.
var target_note: BasicNote
## The current Animation State for this strum
var state: AnimState : set = set_anim_state

var lane: int = -1

var reset_timer: float = 0.0
var coyote_timer: float = 0.0

@onready var sprite: Node = $OffsetSprite
@onready var hold_cover_sprite: Node = $"Hold Cover"

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	hold_cover_sprite.visible = false
	Signals.unpaused.connect(release_note)
	
	offset = SettingsManager.data.offset
	state = AnimState.IDLE
	set_node_type(node_type)

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	target_note = get_prioritized_note(NoahStats.SHIT_RATING_WINDOW)
	
	if target_note:
		if can_press and SettingsManager.data.glow_notes and not ignored_note_types.has(target_note.note_type):
			target_note.modulate = Color(1.5, 1.5, 1.5)
		
		var relative_time: float = target_note.time_difference - offset + (target_note.start_length * GameManager.conductor.seconds_per_beat)
		var hit_window: float = NoahStats.SHIT_RATING_WINDOW
		if relative_time <= -hit_window and coyote_timer <= 0:
			note_list.erase(target_note)
			Signals.note_miss.emit(target_note, lane, get_parent())
			target_note.queue_free()
	
	if auto_play:
		if target_note and !ignored_note_types.has(target_note.note_type):
			if target_note.time_difference <= delta:
				reset_timer = GameManager.conductor.seconds_per_step
				
				if !pressing:
					press_note()
				else:
					hold_note()
	
	# Inputs
	if can_press:
		if target_note:
			anti_mash_timer = Constants.ANTI_SPAM_DURATION
		
		if Input.is_action_just_pressed(input):
			if target_note:
				press_note()
			else:
				if anti_mash_timer > 0:
					Signals.note_miss.emit(null, lane, get_parent())
		
		if Input.is_action_pressed(input):
			if target_note:
				if pressing and target_note.length > 0:
					hold_note()
			elif state != AnimState.GLOW:
				state = AnimState.PRESSED
		
		if Input.is_action_just_released(input):
			release_note()
	
	if reset_timer > 0:
		reset_timer -= delta
		if reset_timer <= 0:
			reset_timer = 0
			state = AnimState.IDLE
	
	if coyote_timer > 0:
		coyote_timer -= delta
		if coyote_timer <= 0:
			Signals.note_miss.emit(target_note, lane, get_parent())
			target_note.hit = true
			target_note.apply_miss_effect()
	
	if anti_mash_timer > 0:
		anti_mash_timer -= delta

# Util
func set_skin(new_skin: NoteSkin) -> void:
	note_skin = new_skin
	
	sprite.sprite_frames = note_skin.strums_texture
	sprite.scale = Vector2.ONE * note_skin.notes_scale
	sprite.offsets = note_skin.offsets
	hold_cover_sprite.offsets = note_skin.offsets
	
	hold_cover_sprite.sprite_frames = note_skin.hold_covers_texture
	hold_cover_sprite.scale = Vector2.ONE * note_skin.hold_covers_scale
	
	if note_skin.pixel_texture:
		sprite.texture_filter = TEXTURE_FILTER_NEAREST
		hold_cover_sprite.texture_filter = TEXTURE_FILTER_NEAREST

func set_anim_state(v: AnimState) -> void:
	state = v
	if state == AnimState.IDLE:
		sprite.play(strum_name + &"_strum")
	elif state == AnimState.PRESSED:
		var animation_name: StringName = &"press_" + strum_name + &"_strum"
		if sprite.animation != animation_name:
			sprite.play(animation_name)
	elif state == AnimState.GLOW:
		var animation_name: StringName = &"glow_" + strum_name + &"_strum"
		if sprite.animation != animation_name:
			sprite.play(animation_name)

func create_note(time: float, length: float, note_type: String, _tempo: float) -> BasicNote:
	var note_instance: BasicNote = note_preload.instantiate()
	
	note_instance.time = time - offset
	note_instance.length = length
	note_instance.start_length = length
	note_instance.note_type = note_type
	note_instance.position.y = PIXELS_PER_SECOND * 10
	note_instance.scroll_speed = scroll_speed
	note_instance.scroll = scroll
	note_instance.tempo = _tempo
	note_instance.lane = lane
	note_instance.id = get_parent().id
	
	note_instance.direction = strum_name
	note_type = Constants.NOTE_TYPES.get(note_type, "")
	note_instance.animation = note_type + strum_name
	
	note_instance.note_skin = note_skin
	
	add_child(note_instance)
	note_list.append(note_instance)
	
	Signals.note_created.emit(note_instance, self)
	return note_instance

# Visuals
func _on_offset_sprite_animation_finished() -> void:
	if state == AnimState.GLOW:
		if !auto_play:
			if pressing:
				sprite.set_frame_and_progress(0, 0)
				sprite.play()
		else:
			sprite.set_frame_and_progress(0, 0)
			sprite.play()


func _on_hold_cover_animation_finished() -> void:
	if hold_cover_sprite.animation == &"start_" + strum_name + &"_cover":
		hold_cover_sprite.play(strum_name + &"_cover")
	
	if hold_cover_sprite.animation == &"end_" + strum_name + &"_cover":
		hold_cover_sprite.visible = false


func create_splash(animation_name: StringName = strum_name + &"_splash") -> void:
	if can_splash and SettingsManager.data.note_splashes and note_skin.splashes_texture:
		var splash_instance = SPLASH_PRELOAD.instantiate()
		
		splash_instance.note_skin = note_skin
		
		add_child(splash_instance)
		splash_instance.sprite.play(animation_name)

## Calls when first pressing the input
func press_note() -> void:
	state = AnimState.GLOW
	coyote_timer = 0
	var hit_time: float = target_note.time - (GameManager.song_position) if !auto_play else 0.0
	
	if target_note.length <= 0:
		target_note.hit = true
		pressing = false
		var hit_rating: NoahStats.HIT_RATING = NoahStats.get_hit_rating(hit_time)
		if hit_rating == NoahStats.HIT_RATING.BAD or hit_rating == NoahStats.HIT_RATING.SHIT:
			target_note.apply_miss_effect()
		else:
			note_list.erase(target_note)
			target_note.queue_free()
	else:
		if !target_note.note.visible:
			target_note.regrabbed = true
		
		if note_skin and note_skin.hold_covers_texture:
			hold_cover_sprite.play(&"start_" + strum_name + &"_cover")
			hold_cover_sprite.visible = true
		
		pressing = true
		target_note.holding = true
	
	Signals.note_hit.emit(target_note, lane, hit_time, get_parent())

## Calls when holding the input
func hold_note() -> void:
	state = AnimState.GLOW
	target_note.position.y = 0
	var temp = target_note.length
	var spb: float = get_relative_seconds_per_beat(target_note)
	target_note.length = ((target_note.time - offset) + (target_note.start_length * spb)) - GameManager.song_position
	target_note.length /= spb
	target_note.note.visible = false
	Signals.note_held.emit(target_note, lane, temp - max(0, target_note.length), get_parent())
	
	if target_note.length <= 0:
		pressing = false
		if can_splash and note_skin and note_skin.hold_covers_texture:
			hold_cover_sprite.play(&"end_" + strum_name + &"_cover")
		else:
			hold_cover_sprite.visible = false
		
		note_list.erase(target_note)
		target_note.queue_free()

## Calls when releasing the input
func release_note() -> void:
	if can_press:
		if pressing:
			pressing = false
			reset_timer = GameManager.conductor.seconds_per_step
			if hold_cover_sprite.animation != &"cover " + strum_name + &" end":
				hold_cover_sprite.visible = false
			
			var note: BasicNote = get_prioritized_note(NoahStats.SHIT_RATING_WINDOW)
			if note:
				# Checks if you were holding a note before releasing
				if target_note:
					if note.length > 0.2:
						note.holding = false
						coyote_timer = GameManager.HOLD_NOTE_LENIENCY
						note.time = GameManager.song_position
						note.start_length = note.length
					else:
						note_list.erase(target_note)
						note.queue_free()
		else:
			state = AnimState.IDLE

## Returns the seconds per beat relative to the given note.
func get_relative_seconds_per_beat(note: Note) -> float:
	return (GameManager.conductor.tempo / note.tempo) * GameManager.conductor.seconds_per_beat

## Returns the highest prioritized note within the hit window.
func get_prioritized_note(hit_window: float) -> BasicNote:
	if note_list.is_empty():
		return null
	
	var target:BasicNote = null
	for note in note_list: 
		if !note:
			continue
		
		if note.hit:
			continue
		
		if note.time_difference > hit_window:
			break
		
		if !ignored_note_types.has(note.note_type):
			return note
		else:
			if !target:
				target = note
	
	return target

func set_scroll_speed(v: float) -> void:
	scroll_speed = v
	
	for note in note_list:
		note.scroll_speed = v

func set_scroll(v: float) -> void:
	scroll = v
	
	for note in note_list:
		note.scroll = v

# clears all notes from this strum
func clear_notes() -> void:
	for note in note_list:
		if is_instance_valid(note):
			note.queue_free()
	
	note_list.clear()
