## ChapterManager — Data-driven Story & Chapter Progression Engine.
## Separates chapter progression from WorldManager scene swaps so multi-chapter
## adventures (e.g. 7-chapter Jungle Mystery) progress seamlessly inside one or more scenes.
extends Node

signal chapter_started(adventure_id: String, chapter: Dictionary)
signal objective_completed(adventure_id: String, chapter_id: String, objective_id: String)
signal chapter_completed(adventure_id: String, chapter_id: String)
signal adventure_story_completed(adventure_id: String)

var _current_manifest: Dictionary = {}
var _current_adventure_id: String = ""
var _current_chapter_index: int = 0
var _completed_objectives: Dictionary = {}

func load_manifest(adventure_id: String) -> Dictionary:
	var canonical := adventure_id.replace("_01", "")
	var candidates := [
		"res://content/adventures/%s/manifest.json" % canonical,
		"res://content/adventures/%s/manifest.json" % adventure_id,
	]
	for path in candidates:
		if FileAccess.file_exists(path):
			var raw := FileAccess.get_file_as_string(path)
			var parsed = JSON.parse_string(raw)
			if parsed is Dictionary:
				_current_manifest = parsed
				_current_adventure_id = adventure_id
				_current_chapter_index = 0
				_completed_objectives.clear()
				print("[ChapterManager] Loaded manifest for %s (%d chapters)" % [
					adventure_id,
					_get_chapters().size()
				])
				return _current_manifest
	push_warning("[ChapterManager] No manifest found for: " + adventure_id)
	return {}

func _get_chapters() -> Array:
	var story = _current_manifest.get("story", {})
	if story is Dictionary:
		var ch = story.get("chapters", [])
		if ch is Array:
			return ch
	return []

func start_chapter(chapter_id: String = "") -> Dictionary:
	var chapters := _get_chapters()
	if chapters.is_empty():
		return {}

	var idx := 0
	if not chapter_id.is_empty():
		for i in range(chapters.size()):
			if str(chapters[i].get("id", "")) == chapter_id:
				idx = i
				break

	_current_chapter_index = idx
	var ch: Dictionary = chapters[idx]
	var audio_cue := str(ch.get("music_cue", ""))
	if not audio_cue.is_empty() and has_node("/root/AudioManager"):
		get_node("/root/AudioManager").play_profile(audio_cue)

	chapter_started.emit(_current_adventure_id, ch)
	AIBridge.send_event_to_flutter({
		"event": "chapter_started",
		"adventure_id": _current_adventure_id,
		"chapter_id": str(ch.get("id", "")),
		"title": str(ch.get("title", "")),
	})
	return ch

func complete_objective(objective_id: String) -> bool:
	var chapters := _get_chapters()
	if _current_chapter_index >= chapters.size():
		return false
	var ch: Dictionary = chapters[_current_chapter_index]
	var cid := str(ch.get("id", ""))
	_completed_objectives[objective_id] = true
	objective_completed.emit(_current_adventure_id, cid, objective_id)

	var required: Array = ch.get("objectives", [])
	for obj in required:
		if not _completed_objectives.get(str(obj), false):
			return false

	# All objectives in current chapter complete -> advance!
	chapter_completed.emit(_current_adventure_id, cid)
	if _current_chapter_index + 1 < chapters.size():
		_current_chapter_index += 1
		start_chapter(str(chapters[_current_chapter_index].get("id", "")))
	else:
		adventure_story_completed.emit(_current_adventure_id)
	return true

func get_current_chapter() -> Dictionary:
	var chapters := _get_chapters()
	if _current_chapter_index < chapters.size():
		return chapters[_current_chapter_index]
	return {}
