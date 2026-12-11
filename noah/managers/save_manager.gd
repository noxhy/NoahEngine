extends Node
class_name SaveManager

const LOAD_PATH = "user://save.res"
static var instance: Save

## Flushes the save in storage.
static func flush():
	ResourceSaver.save(instance, LOAD_PATH)
	print("(SaveManager): Saved song scores and tokens")

## Loads the save from storage.
static func load():
	if !FileAccess.file_exists(LOAD_PATH):
		printerr("(SaveManager): Save File does not exist. Creating a new Save File.")
		instance = Save.new()
		flush()
		return
	
	instance = load(LOAD_PATH)
	if not instance:
		instance = Save.new()
		flush()
		printerr("(SaveManager): Save File could not be loaded. Creating a new Save File.")
	else:
		print("(SaveManager): Loaded song scores and values")

## Sets the results data of a song for a certain difficulty
## Returns true if the new score is a highscore.
static func set_song_stats(song: SongMetadata, difficulty: String, score: int, grade: float) -> bool:
	var is_highscore: bool = false
	var song_stats = instance.song_stats.get(hash(song.resource_path), {})
	if !song_stats.has(difficulty):
		song_stats[difficulty] = {}
	# So you don't have to worry about checking it yourself
	var highscore: int = get_highscore(song, difficulty)
	if (highscore < score):
		song_stats[difficulty]["highscore"] = score
		is_highscore = true
	
	# So you don't have to worry about checking it yourself
	var _grade: float = get_grade(song, difficulty)
	if (_grade < grade):
		song_stats[difficulty]["grade"] = grade
	
	instance.song_stats[hash(song.resource_path)] = song_stats
	flush()
	return is_highscore


## Sets the results data of a week for a certain difficulty
## Returns true if the new score is a highscore.
static func set_week_stats(week: Week, difficulty: String, score: int, grade: float) -> bool:
	var is_highscore: bool = false
	var week_stats = instance.week_stats.get(week, {})
	if !week_stats.has(difficulty):
		week_stats[difficulty] = {}
	# So you don't have to worry about checking it yourself
	var highscore: int = get_week_highscore(week, difficulty)
	if (highscore < score):
		week_stats[difficulty]["highscore"] = score
		is_highscore = true
	
	# So you don't have to worry about checking it yourself
	var _grade: float = get_week_grade(week, difficulty)
	if (_grade < grade):
		week_stats[difficulty]["grade"] = grade
	
	instance.week_stats[hash(week.resource_path)] = week_stats
	flush()
	return is_highscore


## Gets the highscore of the difficulty of the song
static func get_highscore(song: SongMetadata, difficulty: String) -> int:
	var highscore = instance.song_stats.get(hash(song.resource_path), {}).get(difficulty, {}).get("highscore", -1)
	return highscore

## Gets the grade of the difficulty of the song
static func get_grade(song: SongMetadata, difficulty: String) -> float:
	var grade = instance.song_stats.get(hash(song.resource_path), {}).get(difficulty, {}).get("grade", -1)
	return grade

## Gets the highscore of the difficulty of the week
static func get_week_highscore(week: Week, difficulty: String) -> int:
	var highscore = instance.week_stats.get(hash(week.resource_path), {}).get(difficulty, {}).get("highscore", -1)
	return highscore

static func has_week_stats(week: Week) -> bool:
	return instance.week_stats.has(hash(week.resource_path));

## Gets the grade of the difficulty of the week
static func get_week_grade(week: Week, difficulty: String) -> float:
	var grade = instance.week_stats.get(hash(week.resource_path), {}).get(difficulty, {}).get("grade", -1)
	return grade
