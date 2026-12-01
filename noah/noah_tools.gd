extends Resource
class_name NoahTools

static var _tween_options: Dictionary[StringName, Array] = {
	&"backin": [Tween.TRANS_BACK, Tween.EASE_IN],
	&"backinout": [Tween.TRANS_BACK, Tween.EASE_IN_OUT],
	&"backout": [Tween.TRANS_BACK, Tween.EASE_OUT],
	&"backoutin": [Tween.TRANS_BACK, Tween.EASE_OUT_IN],
	&"bouncein": [Tween.TRANS_BOUNCE, Tween.EASE_IN],
	&"bounceinout": [Tween.TRANS_BOUNCE, Tween.EASE_IN_OUT],
	&"bounceout": [Tween.TRANS_BOUNCE, Tween.EASE_OUT],
	&"bounceoutin": [Tween.TRANS_BOUNCE, Tween.EASE_OUT_IN],
	&"circin": [Tween.TRANS_CIRC, Tween.EASE_IN],
	&"circinout": [Tween.TRANS_CIRC, Tween.EASE_IN_OUT],
	&"circout": [Tween.TRANS_CIRC, Tween.EASE_OUT],
	&"circoutin": [Tween.TRANS_CIRC, Tween.EASE_OUT_IN],
	&"cubein": [Tween.TRANS_CUBIC, Tween.EASE_IN],
	&"cubeinout": [Tween.TRANS_CUBIC, Tween.EASE_IN_OUT],
	&"cubeout": [Tween.TRANS_CUBIC, Tween.EASE_OUT],
	&"cubeoutin": [Tween.TRANS_CUBIC, Tween.EASE_OUT_IN],
	&"elasticin": [Tween.TRANS_ELASTIC, Tween.EASE_IN],
	&"elasticinout": [Tween.TRANS_ELASTIC, Tween.EASE_IN_OUT],
	&"elasticout": [Tween.TRANS_ELASTIC, Tween.EASE_OUT],
	&"elasticoutin": [Tween.TRANS_ELASTIC, Tween.EASE_OUT_IN],
	&"expoin": [Tween.TRANS_EXPO, Tween.EASE_IN],
	&"expoinout": [Tween.TRANS_EXPO, Tween.EASE_IN_OUT],
	&"expoout": [Tween.TRANS_EXPO, Tween.EASE_OUT],
	&"expooutin": [Tween.TRANS_EXPO, Tween.EASE_OUT_IN],
	&"quadin": [Tween.TRANS_QUAD, Tween.EASE_IN],
	&"quadinout": [Tween.TRANS_QUAD, Tween.EASE_IN_OUT],
	&"quadout": [Tween.TRANS_QUAD, Tween.EASE_OUT],
	&"quadoutin": [Tween.TRANS_QUAD, Tween.EASE_OUT_IN],
	&"quartin": [Tween.TRANS_QUART, Tween.EASE_IN],
	&"quartinout": [Tween.TRANS_QUART, Tween.EASE_IN_OUT],
	&"quartout": [Tween.TRANS_QUART, Tween.EASE_OUT],
	&"quartoutin": [Tween.TRANS_QUART, Tween.EASE_OUT_IN],
	&"quintin": [Tween.TRANS_QUINT, Tween.EASE_IN],
	&"quintinout": [Tween.TRANS_QUINT, Tween.EASE_IN_OUT],
	&"quintout": [Tween.TRANS_QUINT, Tween.EASE_OUT],
	&"quintoutin": [Tween.TRANS_QUINT, Tween.EASE_OUT_IN],
	&"sinein": [Tween.TRANS_SINE, Tween.EASE_IN],
	&"sineinout": [Tween.TRANS_SINE, Tween.EASE_IN_OUT],
	&"sineout": [Tween.TRANS_SINE, Tween.EASE_OUT],
	&"sineoutin": [Tween.TRANS_SINE, Tween.EASE_OUT_IN],
	&"classic": [Tween.TRANS_CUBIC, Tween.EASE_IN_OUT],
	&"linear": [Tween.TRANS_LINEAR, Tween.EASE_IN],
	# we are gonna fake these
	&"smoothstepin": [Tween.TRANS_SINE, Tween.EASE_IN],
	&"smoothstepout": [Tween.TRANS_SINE, Tween.EASE_OUT],
	&"smoothstepinout": [Tween.TRANS_SINE, Tween.EASE_IN_OUT],
	&"smootherstepin": [Tween.TRANS_QUAD, Tween.EASE_IN],
	&"smootherstepout": [Tween.TRANS_QUAD, Tween.EASE_OUT],
	&"smootherstepinout": [Tween.TRANS_QUAD, Tween.EASE_IN_OUT],
}

## Sorts an array of nodes by their [code]id[/code]. If the nodes do not contain an [code]id[/code] var, sorting will not occur.
static func sort_array_by_id(arr: Array[Node]) -> Array[Node]:
	var sorter:Callable = func(a, b):
		if 'id' in a and 'id' in b:
			if a.id < b.id:
				return true
		return false
	arr.sort_custom(sorter)
	
	return arr

## Converts a float of seconds into a time format of [code]MM:SS.mmm[/code] or [code]MM:SS[/code] if [code]show_mili[/code] is false.
static func format_time(time: float, show_mili: bool = true) -> String:
	var minutes: int = floor(fmod(time, 3600.0) / 60.0)
	var seconds: int = floor(fmod(time, 60.0))
	var milliseconds: int = floor(fmod(time, 1.0) * 100.0)
	
	if show_mili:
		return "%02d:%02d.%02d" % [minutes, seconds, milliseconds]
	else:
		return "%02d:%02d" % [minutes, seconds]

## Formats a string of the list of the display names for the binds of [code]action[/code]
static func get_bind_string(action: StringName, seperator: String = '/') -> String:
	var strings: PackedStringArray
	
	if Global.current_controller == -1:
		var keycodes: Array = SettingsManager.get_keybind(action)
		for keycode in keycodes:
			strings.append(OS.get_keycode_string(keycode))
	else:
		var actions: Array = SettingsManager.get_controller_bind(action)
		for _action in actions:
			strings.append(SettingsManager.translate_joy_bind(-1, _action))
	
	return seperator.join(strings)

## @deprecated: use [member fps_lerp]
static func frame_independent_lerp(a: Variant, b: Variant, decay: float, delta: float) -> Variant:
	return fps_lerp(a, b, decay, delta)

# referenced via https://youtu.be/LSNQuFEDOyQ
## A frame independent lerp. Primary purpose is for the camera
## your decay should be around 1 - 25
static func fps_lerp(a: Variant, b: Variant, decay: float, delta: float) -> Variant:
	return b + (a - b) * exp(-decay * delta)

## Returns an array containing an transition and ease type formatted as [code][TransType, EaseType][/code]
## [br][br]Do not modify the returned array as it will create future unexpected results with this function. If necessary duplicate it.
static func string_to_ease(tween: StringName) -> Array:
	tween = tween.to_lower()
	if _tween_options.has(tween):
		return _tween_options[tween]
	
	return _tween_options[&"linear"]

## Alternative to [member Input.get_axis] that supports [code]just_pressed[/code] actions
static func get_input_axis_just_pressed(negative_action: StringName, positive_action: StringName) -> int:
	return int(Input.is_action_just_pressed(positive_action)) - int(Input.is_action_just_pressed(negative_action))

## Provides a time from [String]. If the time ends with [code]b[/code] or [code]s[/code], it will be converterd to [code]Beats[/code] or [code]Steps[/code]
## [br][br] So [code]"4s"[/code] is equivalent to [code]4 Conductor steps[/code] in seconds
static func string_to_time(formatted_time: String) -> float:
	if formatted_time.ends_with("b"):
		return float(formatted_time.trim_suffix("b")) * GameManager.conductor.seconds_per_beat
	elif formatted_time.ends_with("s"):
		return float(formatted_time.trim_suffix("s")) * GameManager.conductor.seconds_per_step
	elif formatted_time.is_empty():
		return 0
	
	return float(formatted_time)

## Formats a number with the proper ',' separators.
static func format_number(num: float) -> String: 
	var isNegative: bool = num < 0.0
	
	num = absf(num)
	
	var string: String = ''
	var comma: String = ''
	var amount: float = floorf(num)
	
	while amount > 0:
		if string.length() > 0 and comma.length() <= 0:
			comma = ','
		
		var zeroes = ''
		var helper = amount - floorf(amount / 1000) * 1000
		amount = floorf(amount / 1000)
		
		if amount > 0:
			if helper < 100:
				zeroes += '0'
			if helper < 10:
				zeroes += '0'
		string = zeroes + str(int(helper)) + comma + string
	
	if string == '':
		string = '0'
	
	if isNegative:
		string = "-" + string
	
	return string

## Binary searches for both notes and events. param [code]value_set[/code] 0 index must be its time value
static func bsearch_note_data_left_range(value_set: Array, left_range: float) -> int:
	var length: int = value_set.size()
	if length == 0:
		return -1
	
	if value_set[length - 1][0] < left_range:
		return -1
	
	var low: int = 0
	var high: int = length - 1
	while (low <= high):
		var mid: int = (low + high) / 2
		
		if (value_set[mid][0] >= left_range):
			high = mid - 1
		else:
			low = mid + 1
	
	return high + 1

## Binary searches for both notes and events. param [code]value_set[/code] 0 index must be its time value
static func bsearch_note_data_right_range(value_set: Array, right_range: float) -> int:
	var length: int = value_set.size()
	if length == 0:
		return -1
	
	var low: int = 0
	var high: int = length - 1
	while (low <= high):
		var mid: int = (low + high) / 2
		
		if value_set[mid][0] > right_range:
			high = mid - 1
		else:
			low = mid + 1
		
	return low - 1

## Tweens a [Object] property to and back to a value
static func bop_tween(object: Object, property: NodePath, start: Variant, end: Variant, duration: float, trans: Tween.TransitionType, root: Node = Global) -> void:
	var tween: Tween = root.create_tween()
	tween.set_trans(trans)
	
	tween.tween_property(object, property, end, duration * 0.0625).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(object, property, start, duration).set_ease(Tween.EASE_OUT).set_delay(duration * 0.0625)

## No different to [member ResourceSaver.save] but doesnt gut out uids
static func save_resource(resource: Resource, path: String, flags: int = ResourceSaver.FLAG_NONE) -> void:
	var uid = ResourceLoader.get_resource_uid(path)
	if uid == -1:
		uid = ResourceUID.create_id()
		ResourceUID.add_id(uid, path)
	
	ResourceSaver.save(resource, path, flags)
	
	if uid != -1:
		ResourceSaver.set_uid(path, uid)

const DIRECTORY_BLACKLIST: PackedStringArray = [".", "..", ".godot", "addons", "script_templates"]
static var _resource_cache: Dictionary[String, PackedStringArray] = {}
## Returns an array of the filepaths of a resource type
static func get_resource_files(resource_type: GDScript, path: String = "res://") -> PackedStringArray:
	var key: String = str(resource_type.resource_path, '::', path)
	
	if _resource_cache.has(key):
		return _resource_cache[key]
	
	var results: PackedStringArray = []
	@warning_ignore("unused_variable")
	var did_find_resource: bool = false
	
	var dir: DirAccess = DirAccess.open(path)
	dir.list_dir_begin()
	
	var file: String = dir.get_next()
	
	while !file.is_empty():
		if DIRECTORY_BLACKLIST.has(file):
			file = dir.get_next()
			continue
		
		var full_path: String = path.path_join(file)
		if dir.current_is_dir():
			results.append_array(get_resource_files(resource_type, full_path))
		else:
			full_path = full_path.trim_suffix(".remap").trim_suffix(".import")
			
			if not full_path.ends_with(".tres") and not full_path.ends_with(".res"):
				file = dir.get_next()
				continue
			
			var potential_file: bool = false
			var dependencies: PackedStringArray = ResourceLoader.get_dependencies(full_path)
			for dep in dependencies:
				if dep.contains("::"):
					dep = dep.get_slice("::", 2)
				
				if dep.ends_with(".gd"):
					if resource_type.resource_path == dep or is_extending_from_base_script(load(dep), resource_type):
						potential_file = true
						break
			
			if potential_file:
				if is_instance_of(load(full_path), resource_type):
					results.append(full_path)
					did_find_resource = true
			
		file = dir.get_next()
	
	_resource_cache[key] = results
	return results

static func get_files_with_exts(exts: PackedStringArray, path: String = 'res://', excluded_dirs: PackedStringArray = []) -> PackedStringArray:
	var dir: DirAccess = DirAccess.open(path)
	dir.list_dir_begin()
	
	var results: PackedStringArray = []
	
	var file: String = dir.get_next()
	while !file.is_empty():
		if DIRECTORY_BLACKLIST.has(file) or excluded_dirs.has(file):
			file = dir.get_next()
			continue
		
		var full_path: String = path.path_join(file)
		if dir.current_is_dir():
			results.append_array(get_files_with_exts(exts, full_path))
		else:
			if exts.has(full_path.get_extension()):
				results.append(full_path)
		
		file = dir.get_next()
	return results


static func is_extending_from_base_script(a: GDScript, base: GDScript) -> bool:
	if a == base:
		return true
	
	var p = a.get_base_script()
	
	if not p:
		return false
	
	return is_extending_from_base_script(p, base)


static func find_lowest_base_script(a: GDScript) -> GDScript:
	var p = a.get_base_script()
	
	if p == null:
		return a
	
	return find_lowest_base_script(p)

# golden hue ratio or whatever
static func generate_colour_from_string(_str: String) -> Color:
	return Color.from_hsv(fposmod(float(hash(_str)) * 0.618, 1.0), 0.45, 1.0)


static func load_original_resource(res: Resource) -> Resource:
	if not res:
		printerr('(NoahTools): cannot load unique copy of a null file.')
		return res
	
	if res.resource_path.is_empty():
		printerr('(NoahTools): cannot load unique copy of a file that has no path.')
		return res
	
	return ResourceLoader.load(res.resource_path, "", ResourceLoader.CACHE_MODE_IGNORE_DEEP)

## Sets the texture of an [RID].
static func set_texture_to_rid(_rid: RID, texture: Texture2D) -> void:
	if texture is AtlasTexture:
		RenderingServer.canvas_item_add_texture_rect_region(_rid, 
			Rect2(Vector2.ZERO, texture.get_size()), 
				texture.get_rid(),
				texture.region
		)
	else:
		RenderingServer.canvas_item_add_texture_rect(_rid, Rect2(Vector2.ZERO, texture.get_size()), texture.get_rid())

## Gets a value from an array. If the array does not have the index, return 'default'.
static func array_get(array: Array, index: int, default: Variant = null) -> Variant:
	if index < 0:
		index += array.size()
	
	if index >= 0 and index < array.size():
		return array[index]
	
	return default

static var _script_cache: Dictionary[String, PackedStringArray] = {}
## Gets the paths of each script depending on [resource_type]
static func get_script_files(resource_type: GDScript, path: String = "res://") -> PackedStringArray:
	var key: String = str(resource_type.resource_path, '::', path)
	
	if _script_cache.has(key):
		return _script_cache[key]
	
	var results: PackedStringArray = []
	@warning_ignore("unused_variable")
	var did_find_resource: bool = false
	
	var dir: DirAccess = DirAccess.open(path)
	dir.list_dir_begin()
	
	var file: String = dir.get_next()
	
	while !file.is_empty():
		if DIRECTORY_BLACKLIST.has(file):
			file = dir.get_next()
			continue
		
		var full_path: String = path.path_join(file)
		if dir.current_is_dir():
			results.append_array(get_script_files(resource_type, full_path))
		else:
			full_path = full_path.trim_suffix(".remap").trim_suffix(".import")
			
			if not full_path.ends_with(".gd"):
				file = dir.get_next()
				continue
			
			var script: GDScript = load(full_path)
			if resource_type.resource_path == full_path or is_extending_from_base_script(script, resource_type):
				results.append(full_path)
				did_find_resource = true
		
		file = dir.get_next()
	
	_script_cache[key] = results
	return results
