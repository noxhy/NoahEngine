@icon("res://addons/at-icons/node/human.svg")

@tool
extends Node
## The main class for characters in a song, such as the player, enemy, or metronome.
class_name Character

static func anim_context_from_string(_str: String) -> AnimContext:
	match _str.to_lower().strip_edges():
		"sing": return AnimContext.SING
		"dance": return AnimContext.DANCE
		"locked": return AnimContext.LOCKED
		"special": return AnimContext.SPECIAL
	
	return AnimContext.DEFAULT

## When calling an animation, it is important to also call context with it:
enum AnimContext {
	## Default context, provides no unique behavior
	DEFAULT = 0,
	## Sing poses (ex: left, down, up, right). functionally the same as [code]DEFAULT[/code]
	SING = 1,
	## Idle animations
	DANCE = 2,
	## Will not play any other animations unless manually changed.
	## [br][br][color=khaki]An exception to this is attempting to play another locked animation[/color]
	LOCKED = 3,
	## Prevents dancing until another animation is played.
	SPECIAL = 4
}

@warning_ignore("unused_private_class_variable")
@export_tool_button("Save Offset", "Save") var _save_button: Callable = self._save_offset
@warning_ignore("unused_private_class_variable")
@export_tool_button("Reset Position to offset", "UndoRedo") var _reset_button: Callable = self._reset_position

@export_enum("Behind", "Infront") var _ghost_layering: int = 0:
	set(v):
		_ghost_layering = v
		update_ghost()

##The actual sprite node that will be used to play the anims. If not assigned, it will fallback to
@export_custom(PROPERTY_HINT_NODE_TYPE, "AnimationPlayer,AnimatedSprite2D,AnimatedSprite3D,AnimateSymbol2D") var animation_player: Node:
	set(v):
		animation_player = v
		update_configuration_warnings()
		_hook_debug_signals()
		
		update_ghost()

@export_category("Animation Config")
## Dictionary of given animation id's and their [SpriteFrames] animation.
## [br][br][b]Example:[/b] [code]{"idle": "BF idle dance"}[/code]
@export var animation_names: Dictionary[StringName, StringName] = {}:
	set(v):
		animation_names = v
		update_ghost()

@export var offsets: Dictionary[StringName, Vector2] = {}:
	set(v):
		offsets = v
		update_ghost()

## Points in an animation that should loop. The vector2's are treated as [code]x = start, y = end[/code].
## [br][br]If there is a loop point set, whenever the frame/time reaches the end it will seek to the start of the loop point.
## [br][br]If the end point is -1, the end of the animation will be used.
## [br][br][color=khaki]NOTE:[/color] the animation name must be the [b]Value[/b] defined in [member animation_names]. Not the key.
@export var loop_points: Dictionary[StringName, Vector2] = {}:
	set(v):
		loop_points = v
		update_ghost()

@export_group("Gameplay")
## The idle animations. Whenever the character "dance's" they will cycle through this list.
@export var dance_animations: Array[StringName] = [&"idle"]:
	set(v):
		dance_animations = v
		update_ghost()
## Bops at the rate of the divisor of the amount of beats per measure.
## [br][color=khaki]Note:[/color] If the rate is 0, the rate will be every beat.
@export_range(0, 1, 1, "suffix:divisions", "or_greater") var dance_rate: int = 2
## When calling an animation, the id will be appended to this value.
## [br][br][b]Example:[/b] [code]"left"[/code] → [code]"mom_left"[/code]
@export var animation_prefix: StringName = &"":
	set(v):
		animation_prefix = v
		update_ghost()
## How many steps an animation can play before being able to revert to idle.
@export_custom(PROPERTY_HINT_NONE, 'suffix:steps') var sing_duration: int = 6

@export_group("UI")
## Icons that are displayed in the ui. Can include [code]default[/code], [code]winning[/code] or [code]losing[/code].
@export_file("*.tres", "*.res") var icons: String
@export var color: Color = Color.WHITE

## The current dance animation to be played.
var current_dance: int = 0
## The current animation ID.
var current_animation: StringName = dance_animations[0]
## The current [enum AnimContext]
var current_context: AnimContext = AnimContext.DEFAULT
var can_dance: bool = true
## Used to make an animation loop at the given [code]hold_frame[/code] until given another animation.
var is_in_loop_anim: bool : get = get_is_in_loop_anim
## Time elapsed since the character has started singing.
var sing_time: float = 0.0

var _ghost_sprite: Node = null

var _warned_anims:Array[StringName] = []

func get_is_in_loop_anim() -> bool:
	return animation_names.has(current_animation) and loop_points.has(animation_names[current_animation])

func _ready() -> void:
	
	if not animation_player:
		printerr("(Character[%s]) animation player was not set and could not be found." % name)
		return
	
	if Engine.is_editor_hint():
		_hook_debug_signals()
	else:
		Signals.conductor_beat_hit.connect(on_beat_hit)
	
	dance()

## Plays an animation with the given [enum AnimContext]. Setting [param restart] to [code]true[/code] will replay the animation from the beginning.
## Setting a [param time] will make the animation play within the given time.
func play_animation(anim_id: StringName = &"", context: AnimContext = AnimContext.DEFAULT, restart: bool = true, time: float = 0.0) -> void:
	if not animation_player:
		return
	if current_context == AnimContext.LOCKED and context != AnimContext.LOCKED: #if its locked and we try to play another lock allow it
		return
	
	if current_context == AnimContext.SPECIAL and context < 3: #if we r special and the next is speicla or lock allow that
		return
	
	anim_id = strip_potential_prefix(anim_id)
	var animation_name: StringName = anim_id_to_anim_name(StringName(animation_prefix + anim_id))
	
	if animation_name.is_empty():
		if not _warned_anims.has(anim_id):
			printerr("(Character[", self.name, "]) ",'does not have "', StringName(animation_prefix + anim_id), '" animation')
			_warned_anims.append(anim_id)
		return
	
	current_animation = anim_id
	current_context = context
	
	if animation_player is AnimationPlayer:
		_play_animation_ANIMATIONPLAYER(animation_name, restart, time)
	elif animation_player is AnimateSymbol2D:
		_play_animation_ANIMATESYMBOL(animation_name, restart, time)
	elif animation_player is AnimatedSprite2D or animation_player is AnimatedSprite3D:
		_play_animation_ANIMATEDSPRITE(animation_name, restart, time)
	
	set_sing_timer(get_anim_duration_secs(animation_name) - time)


func sing(direction: StringName, time: float = 0.0) -> void:
	play_animation(direction, AnimContext.SING, true, time)
	set_sing_timer()

func miss(direction: StringName, time: float = 0.0) -> void:
	play_animation(&"miss_" + direction, AnimContext.SING, true, time)

func _process(delta: float) -> void:
	if not Engine.is_editor_hint():
		if is_in_loop_anim:
			process_loop_animation()
		
		sing_time -= delta
		if sing_time <= 0 and !can_dance:
			can_dance = true
			
## attempts to ensure a anim is valid. If there is no anim but a prefix, the prefix will be stripped and check again until a anim is found.
func strip_potential_prefix(anim_id: StringName) -> StringName:
	if animation_names.has(anim_id):
		return anim_id
	
	if anim_id.find('_') != -1:
		var fixed_id = anim_id.substr(anim_id.find('_') + 1)
		return strip_potential_prefix(fixed_id)
	
	return &""

## Gets the defined animation name for the player by anim id
func anim_id_to_anim_name(anim_id: StringName = &"") -> StringName:
	if animation_names.has(anim_id):
		return animation_names[anim_id]
	return &""

## Sets [member animation_prefix]
func set_prefix(prefix: StringName) -> void:
	animation_prefix = prefix

## Lets an animation loop at the given [code]hold_frame[/code] until given another animation.
func process_loop_animation() -> void:
	if !animation_player: return
	
	var anim: StringName = anim_id_to_anim_name(current_animation)
	
	if anim.is_empty():
		return
	
	if not loop_points.has(anim):
		return
	
	if animation_player is AnimationPlayer:
		_hold_animation_ANIMATIONPLAYER(anim)
	elif animation_player is AnimateSymbol2D:
		_hold_animation_ANIMATESYMBOL(anim)
	elif animation_player is AnimatedSprite2D or animation_player is AnimatedSprite3D:
		_hold_animation_ANIMATEDSPRITE(anim)

## Play the current idle animation.
func dance(restart: bool = true, time: float = -1.0) -> void:
	if !can_dance and !dance_animations.has(current_animation):
		return
	
	var dance_to_play: StringName = dance_animations[current_dance]
	play_animation(dance_to_play, AnimContext.DANCE, restart, time)
	
	current_dance = wrapi(current_dance + 1, 0, dance_animations.size())

## Sets the sing timer, characters cannot return to idle until this timer is finished.
func set_sing_timer(time: float = -1) -> void:
	if time == -1:
		time = sing_duration
		if GameManager.conductor:
			time *= GameManager.conductor.seconds_per_step
	
	sing_time = time
	can_dance = false

func on_beat_hit(current_beat: int, measure_relative: int) -> void:
	var has_measure: bool = false
	if dance_rate > 0 and GameManager.conductor:
		for i in range(dance_rate):
			if GameManager.conductor.numerator * i % 2 == 0 and measure_relative == (GameManager.conductor.numerator * i / dance_rate):
				has_measure = true
				break
	else:
		has_measure = true
	
	if has_measure:
		var restart: bool = is_anim_looped(anim_id_to_anim_name(dance_animations[current_dance]))
		dance(restart)

func is_anim_looped(anim: StringName) -> bool:
	if animation_player is AnimationPlayer:
		return _is_anim_looped_ANIMATIONPLAYER(anim)
	elif animation_player is AnimateSymbol2D:
		return _is_anim_looped_ANIMATESYMBOL(anim)
	elif animation_player is AnimatedSprite2D or animation_player is AnimatedSprite3D:
		return _is_anim_looped_ANIMATEDSPRITE(anim)
	return false

func get_anim_duration_secs(anim: StringName) -> float:
	
	if animation_player is AnimationPlayer:
		return _get_anim_duration_secs_ANIMATIONPLAYER(anim)
	elif animation_player is AnimateSymbol2D:
		return _get_anim_duration_secs_ANIMATESYMBOL(anim)
	elif animation_player is AnimatedSprite2D or animation_player is AnimatedSprite3D:
		return _get_anim_duration_secs_ANIMATEDSPRITE(anim)
	
	return 0.0

func _get_anim_duration_secs_ANIMATEDSPRITE(anim: StringName) -> float:
	if not animation_player.sprite_frames:
		return 0.0
	
	if not animation_player.sprite_frames.has_animation(anim):
		return 0.0
	
	var animation_speed: float = animation_player.sprite_frames.get_animation_speed(anim)
	var frame_count: int = animation_player.sprite_frames.get_frame_count(anim)
	
	return frame_count / animation_speed

func _get_anim_duration_secs_ANIMATESYMBOL(anim: StringName) -> float:
	if not animation_player._current_library:
		return 0.0
	
	if not animation_player._current_library.has_symbol(anim):
		return 0.0
	
	return animation_player._current_library.get_symbol_length(anim) / animation_player._current_library.get_framerate()

func _get_anim_duration_secs_ANIMATIONPLAYER(anim: StringName) -> float:
	if not animation_player.has_animation(anim):
		return 0.0
	
	return animation_player.get_animation(anim).length

func _play_animation_ANIMATEDSPRITE(anim: StringName = &"", restart: bool = true, time: float = 0.0) -> void:
	if not animation_player.sprite_frames:
		return
	
	if offsets.has(anim):
		var offsets_to_use = offsets[anim]
		
		if animation_player is AnimatedSprite3D:
			animation_player.offset.x = offsets_to_use.x
			animation_player.offset.y = -offsets_to_use.y
		else:
			animation_player.position.x = offsets_to_use.x
			animation_player.position.y = offsets_to_use.y
	
	animation_player.play(anim, 1)
	if restart:
		var t: float = time * animation_player.sprite_frames.get_animation_speed(anim)
		animation_player.set_frame_and_progress(floori(t), fmod(t, 1.0))
	

func _play_animation_ANIMATIONPLAYER(anim: StringName = &"", restart: bool = true, time: float = 0.0) -> void:
	if not animation_player.has_animation(anim):
		return
	
	animation_player.play(anim)
	if restart:
		animation_player.seek(time, true)
	

func _play_animation_ANIMATESYMBOL(anim: StringName = &"", restart: bool = true, time: float = 0.0) -> void:
	var raw_atlas = animation_player._current_library
	
	if offsets.has(anim):
		animation_player.position = offsets[anim]
	
	animation_player.symbol = anim
	animation_player.playing = true
	
	if restart:
		animation_player.frame = 0
		var t: float = time * raw_atlas.get_framerate()
		animation_player.frame = floori(t)
		animation_player.frame_progress = fmod(t, 1.0)

func _is_anim_looped_ANIMATEDSPRITE(anim: StringName) -> bool:
	if not animation_player.sprite_frames:
		return false
	
	return animation_player.sprite_frames.get_animation_loop(anim)

func _is_anim_looped_ANIMATESYMBOL(anim: StringName) -> bool:
	return animation_player.loop

func _is_anim_looped_ANIMATIONPLAYER(anim: StringName) -> bool:
	if not animation_player.has_animation(anim):
		return false
	
	return animation_player.get_animation(anim).loop_mode != Animation.LOOP_NONE
	
func _hold_animation_ANIMATEDSPRITE(anim: StringName) -> void:
	if not animation_player.sprite_frames:
		return
	
	if animation_player.sprite_frames.get_animation_loop_mode(anim) != SpriteFrames.LoopMode.LOOP_NONE:
		return
	
	var point: Vector2 = loop_points[anim]
	
	var cur_frame: int = animation_player.frame
	
	var end_frame: int = animation_player.sprite_frames.get_frame_count(anim) - 1 if point.y < point.x else point.y
	
	if cur_frame >= end_frame and animation_player.frame_progress == 1:
		animation_player.frame = point.x
	
	animation_player.play()

func _hold_animation_ANIMATESYMBOL(anim: StringName) -> void:
	if not animation_player._current_library:
		return
	
	if animation_player.loop:
		return
	
	var point: Vector2 = loop_points[anim]
	
	var cur_frame = animation_player.frame
	
	var end_frame: int = animation_player.get_symbol_length() - 1 if point.y < point.x else point.y
	
	if cur_frame >= end_frame and animation_player.frame_progress == 1:
		animation_player.frame = end_frame
	
	animation_player.playing = true

func _hold_animation_ANIMATIONPLAYER(anim: StringName) -> void:
	if animation_player.get_animation(anim).loop_mode != Animation.LOOP_NONE:
		return
	
	var point: Vector2 = loop_points[anim]
	
	var cur_time: float = animation_player.current_animation_position
	
	var end_time: int = animation_player.current_animation_length if point.y < point.x else point.y
	
	if cur_time >= end_time:
		animation_player.play()
		animation_player.seek(point.x, true)

#region Tool funcs

func _notification(what: int) -> void:
	if what == NOTIFICATION_PROCESS:
		if Engine.is_editor_hint():
			_editor_process(0.0)
			
func _editor_process(delta: float) -> void:
	var is_player_added = animation_player != null
	if is_player_added:
		is_player_added = animation_player.get_parent() != null
	
	if not is_player_added and _ghost_sprite:
		_cleanup_ghost()

func _hook_debug_signals() -> void:
	if not Engine.is_editor_hint():
		return
	
	if not animation_player:
		return
	
	if animation_player is AnimateSymbol2D:
		if not animation_player.is_connected(&"symbol_changed", update_ghost):
			animation_player.connect(&"symbol_changed", update_ghost)
	elif animation_player is not AnimationPlayer:
		if not animation_player.is_connected(&"animation_changed", update_ghost):
			animation_player.connect(&"animation_changed", update_ghost)
	
	update_ghost()

func _is_character_root() -> bool:
	if not is_inside_tree():
		return false
	
	return get_tree().edited_scene_root == self

func _cleanup_ghost() -> void:
	if _ghost_sprite:
		remove_child(_ghost_sprite)
		_ghost_sprite.queue_free()

func _get_configuration_warnings() -> PackedStringArray:
	var warnings: PackedStringArray = []
	
	if !animation_player:
		warnings.append("Please assign an animation player to this node")
	
	return warnings

## [b]Tool Script[/b] - Used for offsetring.
## [br][br]Updates the position and texture of the ghost sprite. 
func update_ghost():
	if !Engine.is_editor_hint() or not _is_character_root():
		return
	
	_cleanup_ghost()
	
	if animation_player:
		if animation_player is AnimatedSprite2D:
			_ghost_sprite = Sprite2D.new()
			
			if animation_player.sprite_frames:
				if dance_animations.size() > 0:
					var animation_name: StringName = anim_id_to_anim_name(dance_animations[0])
					if animation_player.sprite_frames.has_animation(animation_name):
						_ghost_sprite.texture = animation_player.sprite_frames.get_frame_texture(
							animation_name, animation_player.sprite_frames.get_frame_count(animation_name) - 1)
					_ghost_sprite.position = offsets.get(animation_name, Vector2.ZERO)
					_ghost_sprite.offset = animation_player.offset
			
			_ghost_sprite.modulate = Color(1.825, 1.825, 1.825, 0.5)
			_ghost_sprite.z_index = animation_player.z_index
			_ghost_sprite.texture_filter = animation_player.texture_filter
			_ghost_sprite.scale = animation_player.scale
			_ghost_sprite.centered = animation_player.centered
		elif animation_player is AnimateSymbol2D:
			_ghost_sprite = AnimateSymbol2D.new()
			_ghost_sprite.symbol_libraries = animation_player.symbol_libraries
			
			if dance_animations.size() > 0:
				var animation_name: StringName = anim_id_to_anim_name(dance_animations[0])
				if _ghost_sprite._current_library.has_symbol(animation_name):
					_ghost_sprite.symbol = animation_name
				_ghost_sprite.frame = _ghost_sprite.get_symbol_length() - 1
				_ghost_sprite.position = offsets.get(animation_name, Vector2.ZERO)
				_ghost_sprite.offset = animation_player.offset
			
			_ghost_sprite.modulate = Color(1.825, 1.825, 1.825, 0.5)
			_ghost_sprite.z_index = animation_player.z_index
			_ghost_sprite.texture_filter = animation_player.texture_filter
			_ghost_sprite.scale = animation_player.scale
			_ghost_sprite.centered = animation_player.centered
		
		match _ghost_layering:
			0:
				_ghost_sprite.z_index -= 1
			
			1:
				_ghost_sprite.z_index += 1
		
		add_child(_ghost_sprite)

## [b]Tool Script[/b] - Used for offsetring.
## [br][br]Resets the current sprite back to the corresponding offset.
func _reset_position():
	if !Engine.is_editor_hint():
		return
		
	if animation_player:
		if animation_player is AnimatedSprite2D:
			var undo_redo = __get_editor_undo_redo()
			undo_redo.create_action("Reset Position")
			undo_redo.add_do_property(animation_player, &"position", offsets.get(animation_player.animation, Vector2.ZERO))
			undo_redo.add_undo_property(animation_player, &"position", animation_player.position)
			undo_redo.commit_action()
		elif animation_player is AnimateSymbol2D:
			var undo_redo = __get_editor_undo_redo()
			undo_redo.create_action("Reset Position")
			undo_redo.add_do_property(animation_player, &"position", offsets.get(animation_player.symbol, Vector2.ZERO))
			undo_redo.add_undo_property(animation_player, &"position", animation_player.position)
			undo_redo.commit_action()


## [b]Tool Script[/b] - Used for offsetring.
## [br][br]Saves the offset into the [member offsets] dictionary.
func _save_offset():
	if !Engine.is_editor_hint():
		return
	
	if animation_player:
		if animation_player is AnimatedSprite2D or animation_player is AnimatedSprite3D:
			var undo_redo = __get_editor_undo_redo()
			undo_redo.create_action("Save Offset")
			var temp: Dictionary[StringName, Vector2] = offsets.duplicate(true)
			temp[animation_player.animation] = animation_player.position
			undo_redo.add_do_property(self, &"offsets", temp)
			undo_redo.add_undo_property(self, &"offsets", self.offsets)
			undo_redo.commit_action()
		elif animation_player is AnimateSymbol2D:
			var undo_redo = __get_editor_undo_redo()
			undo_redo.create_action("Save Offset")
			var temp: Dictionary[StringName, Vector2] = offsets.duplicate(true)
			temp[animation_player.symbol] = animation_player.position
			undo_redo.add_do_property(self, &"offsets", temp)
			undo_redo.add_undo_property(self, &"offsets", self.offsets)
			undo_redo.commit_action()

## helper function to get the editors undo and redo.
## only works in editor dont use this elsewhere
func __get_editor_undo_redo() -> Object:
	var ei: Object = Engine.get_singleton(&"EditorInterface")
	if not ei:
		return null
	
	var undo_redo: Object = ei.get_editor_undo_redo()
	return undo_redo
#endregion
