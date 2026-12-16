class_name LegendaryEncounterDirector
extends Node

## Directs thematic arrival cutscenes, camera sweeps, particle bursts, and unique
## boss theme songs for all 13 new Mesozoic Legendaries/Mythicals AND imported IF2 classics!

signal cutscene_started(legendary_id: String, spec: Dictionary)
signal cutscene_finished(legendary_id: String)

@export var sound_manager: AmberSoundManager
@export var camera: DSCameraController

var _encounters: Dictionary = {}

func _ready() -> void:
	if FileAccess.file_exists("res://data/legendary_scenes.json"):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/legendary_scenes.json"))
		if parsed is Dictionary:
			_encounters = parsed.get("legendary_encounters", {})

func get_encounter_spec(legendary_id: String) -> Dictionary:
	return _encounters.get(legendary_id, {})

func trigger_legendary_arrival(legendary_id: String) -> void:
	var spec: Dictionary = _encounters.get(legendary_id, {})
	if spec.is_empty():
		return
	cutscene_started.emit(legendary_id, spec)
	if camera:
		camera.set_camera_zone(16.0, -14.0, 6.4)
	if sound_manager and spec.has("theme_song"):
		sound_manager.play_legendary_theme(legendary_id, spec["theme_song"])
	for beat in spec.get("visual_beats", []):
		print("[LEGENDARY CUTSCENE — %s] %s" % [str(spec.get("name", legendary_id)), str(beat)])
		await get_tree().create_timer(1.1).timeout
	if camera:
		camera.reset_camera_zone()
	cutscene_finished.emit(legendary_id)
