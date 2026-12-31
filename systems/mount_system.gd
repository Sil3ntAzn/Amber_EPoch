class_name MountSystem
extends RefCounted

## Prehistoric Rideable Mount System (KEY_MOUNT_WHISTLE — res://systems/mount_system.gd).
##
## Works alongside the Amber-Drive Paleo-Bike, unlocking 3 iconic prehistoric mounts
## as regional Kindle Isles milestones are cleared:
##  1. Tricerock Ram   (Trial #1 / Ochrebasin)  — Smashes cracked basalt boulders (1.45x speed)
##  2. Swift Raptor    (Trial #2 / Fernhollow)  — High-speed overland sprinting   (1.95x speed)
##  3. Plesio Skimmer  (Trial #3 / Bogstilt)    — Fast open-water traversal       (1.75x speed)
##
## Toggled cleanly via hotkey ([V]) or radial mount selector on OverworldPlayer.

const MOUNT_TRICEROCK: String = "tricerock_ram"
const MOUNT_RAPTOR: String = "swift_raptor"
const MOUNT_PLESIO: String = "plesio_skimmer"

const MOUNT_CATALOG: Dictionary = {
	MOUNT_TRICEROCK: {
		"display_name": "Basaltrike Ram",
		"species_id": "tricerock",
		"unlock_trial_count": 1,
		"speed_mult": 1.45,
		"can_smash_boulders": true,
		"can_cross_water": false,
		"accent": Color("#D88238"),
		"description": "Armored tri-horned charger capable of smashing cracked basalt boulders!",
	},
	MOUNT_RAPTOR: {
		"display_name": "Swift Raptor",
		"species_id": "velorix",
		"unlock_trial_count": 2,
		"speed_mult": 1.95,
		"can_smash_boulders": false,
		"can_cross_water": false,
		"accent": Color("#FF5E3A"),
		"description": "Feathered Mesozoic sprinter built for blazing overland speed across routes!",
	},
	MOUNT_PLESIO: {
		"display_name": "Plesio Skimmer",
		"species_id": "thalassor",
		"unlock_trial_count": 3,
		"speed_mult": 1.75,
		"can_smash_boulders": false,
		"can_cross_water": true,
		"accent": Color("#38B2F0"),
		"description": "Graceful aquatic pleiosaur mount for rapid open-water & lagoon traversal!",
	},
}

const MOUNT_ORDER: Array[String] = [MOUNT_TRICEROCK, MOUNT_RAPTOR, MOUNT_PLESIO]


static func has_mount_whistle() -> bool:
	if GameState == null:
		return false
	return bool(GameState.get_flag(StoryFlags.HAS_MOUNT_WHISTLE, false)) or int(GameState.bag.get(StoryFlags.KEY_MOUNT_WHISTLE, 0)) > 0


static func grant_mount_whistle(auto_save: bool = false) -> void:
	if GameState == null:
		return
	GameState.set_flag(StoryFlags.HAS_MOUNT_WHISTLE, true, false)
	GameState.bag[StoryFlags.KEY_MOUNT_WHISTLE] = maxi(1, int(GameState.bag.get(StoryFlags.KEY_MOUNT_WHISTLE, 0)))
	sync_milestone_mounts(false)
	if auto_save:
		GameState.save_game()


static func unlock_mount(mount_id: String, auto_save: bool = false) -> bool:
	var key := mount_id.strip_edges().to_lower()
	if GameState == null or not MOUNT_CATALOG.has(key):
		return false
	if not GameState.unlocked_mounts.has(key):
		GameState.unlocked_mounts.append(key)
	if auto_save:
		GameState.save_game()
	return true


static func sync_milestone_mounts(auto_save: bool = false) -> Array[String]:
	var newly: Array[String] = []
	if GameState == null:
		return newly
	var trials := GameState.cleared_apex_trials.size()
	for mid in MOUNT_ORDER:
		var need := int((MOUNT_CATALOG[mid] as Dictionary).get("unlock_trial_count", 1))
		if trials >= need and not GameState.unlocked_mounts.has(mid):
			GameState.unlocked_mounts.append(mid)
			newly.append(mid)
	if auto_save and not newly.is_empty():
		GameState.save_game()
	return newly


static func is_mount_unlocked(mount_id: String) -> bool:
	if GameState == null:
		return false
	var key := mount_id.strip_edges().to_lower()
	if GameState.unlocked_mounts.has(key):
		return true
	if MOUNT_CATALOG.has(key):
		var need := int((MOUNT_CATALOG[key] as Dictionary).get("unlock_trial_count", 99))
		return GameState.cleared_apex_trials.size() >= need
	return false


static func get_unlocked_mounts() -> Array[String]:
	var out: Array[String] = []
	for mid in MOUNT_ORDER:
		if is_mount_unlocked(mid):
			out.append(mid)
	return out


static func get_active_mount_id() -> String:
	return GameState.active_mount_id if GameState != null else ""


static func get_active_mount_meta() -> Dictionary:
	var mid := get_active_mount_id()
	if mid.is_empty() or not MOUNT_CATALOG.has(mid):
		return {}
	return (MOUNT_CATALOG[mid] as Dictionary).duplicate(true)


static func get_active_speed_multiplier() -> float:
	var meta := get_active_mount_meta()
	return float(meta.get("speed_mult", 1.0)) if not meta.is_empty() else 1.0


static func can_smash_boulders() -> bool:
	return bool(get_active_mount_meta().get("can_smash_boulders", false))


static func can_cross_water() -> bool:
	return bool(get_active_mount_meta().get("can_cross_water", false))


static func summon_mount(mount_id: String, player: OverworldPlayer = null, auto_save: bool = false) -> Dictionary:
	var key := mount_id.strip_edges().to_lower()
	if not has_mount_whistle():
		return { "ok": false, "reason": "missing_mount_whistle" }
	if not MOUNT_CATALOG.has(key) or not is_mount_unlocked(key):
		return { "ok": false, "reason": "mount_locked", "mount_id": key }
	if player != null and player.is_in_indoor_scene():
		return { "ok": false, "reason": "indoors" }

	if player != null and player.is_riding_bike:
		player.dismount_bicycle(true, false)
	GameState.active_mount_id = key
	if player != null:
		player.apply_active_mount_state(key)
	var meta := MOUNT_CATALOG[key] as Dictionary
	if AudioManager != null:
		AudioManager.play_cry(str(meta.get("species_id", "tricerock")), 1.0)
	if auto_save:
		GameState.save_game()
	return {
		"ok": true,
		"mount_id": key,
		"display_name": str(meta.get("display_name", key)),
		"speed_mult": float(meta.get("speed_mult", 1.0)),
		"can_smash_boulders": bool(meta.get("can_smash_boulders", false)),
		"can_cross_water": bool(meta.get("can_cross_water", false)),
	}


static func dismount(player: OverworldPlayer = null, auto_save: bool = false) -> Dictionary:
	var prev := get_active_mount_id()
	if GameState != null:
		GameState.active_mount_id = ""
	if player != null:
		player.apply_active_mount_state("")
	if auto_save and GameState != null:
		GameState.save_game()
	return { "ok": true, "previous_mount": prev }


static func cycle_mount(player: OverworldPlayer = null, auto_save: bool = false) -> Dictionary:
	if not has_mount_whistle():
		return { "ok": false, "reason": "missing_mount_whistle" }
	var avail := get_unlocked_mounts()
	if avail.is_empty():
		return { "ok": false, "reason": "no_mounts_unlocked" }
	var cur := get_active_mount_id()
	if cur.is_empty():
		return summon_mount(avail[0], player, auto_save)
	var idx := avail.find(cur)
	if idx < 0 or idx + 1 >= avail.size():
		return dismount(player, auto_save)
	return summon_mount(avail[idx + 1], player, auto_save)
