class_name LegendarySanctuaryShrine
extends StaticBody2D

## Interactable Overworld Legendary Sanctuary Shrine Monument.
## Placed across the 6 Fusion Archipelago islands; checks optional key items / field gear
## (e.g., deep_dive_module, thermal_skimmer), bookmarks exact doorstep return coordinates,
## and fades cleanly into its dedicated LegendarySanctuaryChamber .tscn boss chamber.

# These four relics were catalogued but had no source. A Champion can
# extract each one at its own monument, including on pre-update saves.
const Habitat := preload("res://scripts/world/legendary_trail.gd")
const RELIC_SCANS := {
	"cryo_shard": "A tooth of blue ice slides free of a fossil jaw.",
	"storm_glass_prism": "Lightning in a fossil wing splits into seven colors.",
	"apex_resonance_key": "Two fossil spirals turn together in the lock.",
	"abyssal_tide_orb": "A pearl rolls out of an ancient shell at low tide.",
}

signal shrine_entered(sanctuary_id: String, chamber_scene_path: String)
signal shrine_blocked(reason: String)

@export var sanctuary_id: String = "sanctuary_glacier_vault"
@export var shrine_title: String = "LEGENDARY SANCTUARY SHRINE"
@export_file("*.tscn") var chamber_scene_path: String = "res://overworld/sanctuaries/sanctuary_glacier_vault.tscn"
@export var required_key_item: String = ""
@export var required_flag: String = ""
@export var exit_tile_offset: Vector2 = Vector2(0.0, 22.0)
@export var accent_color: Color = Color(0.0, 0.90, 1.0)
@export var secondary_color: Color = Color(1.0, 0.69, 0.13)
@export var perform_scene_change: bool = true
@export var fade_duration: float = 0.24
@export var pixel_font: Font

var _is_entering: bool = false
var _anim_t: float = 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not is_in_group("legendary_sanctuary_shrines"):
		add_to_group("legendary_sanctuary_shrines")
	if get_node_or_null("CollisionShape2D") == null:
		var col := CollisionShape2D.new()
		col.name = "CollisionShape2D"
		var shape := RectangleShape2D.new()
		shape.size = Vector2(34.0, 20.0)
		col.shape = shape
		add_child(col)


func _process(delta: float) -> void:
	_anim_t += delta
	queue_redraw()


func get_interact_prompt() -> String:
	if _can_scan_relic():
		return "SCAN FOSSIL"
	var id := Habitat.species_at(chamber_scene_path)
	if not id.is_empty(): return "EXPLORE " + str(Habitat.blueprint(id).domain_name).to_upper()
	return "ENTER %s" % shrine_title.to_upper()


func _has_relic(key: String) -> bool:
	return int(GameState.bag.get(key, 0)) > 0 or bool(GameState.get_flag("has_" + key, false)) or bool(GameState.get_flag(key + "_unlocked", false))


func _can_scan_relic() -> bool:
	return (RELIC_SCANS.has(required_key_item) and not _has_relic(required_key_item)
		and (required_flag.is_empty() or bool(GameState.get_flag(required_flag, false)))
		and (GameState.is_prime_sovereign or bool(GameState.get_flag("champion_defeated", false))))


func can_enter() -> Dictionary:
	if sanctuary_id == "amber_preserve_sanctuary" and not GameState.is_regional_paleodex_complete():
		return {"ok": false, "reason": "Finish the regional Paleodex to enter the Preserve. %d / %d caught." % [
			GameState.get_regional_paleodex_caught_count(), GameState.get_regional_paleodex_total_count()]}
	if not required_flag.strip_edges().is_empty():
		if not bool(GameState.get_flag(required_flag.strip_edges(), false)):
			return { "ok": false, "reason": "Requires %s!" % required_flag.replace("_", " ").capitalize() }
	if not required_key_item.strip_edges().is_empty():
		var k := required_key_item.strip_edges().to_lower()
		if not _has_relic(k):
			if RELIC_SCANS.has(k):
				return { "ok": false, "reason": "Return as Champion to scan for the %s." % k.capitalize() }
			return { "ok": false, "reason": "Requires %s!" % k.replace("_", " ").capitalize() }
	return { "ok": true, "reason": "" }


func interact(player: OverworldPlayer = null) -> Dictionary:
	if _is_entering:
		return { "ok": false, "reason": "entering" }
	if _can_scan_relic():
		var key := required_key_item
		GameState.add_item(key, 1)
		GameState.set_flag("has_" + key, true, true)
		AudioManager.play_jingle("item_get")
		HUDToastManager.show_banner(key.capitalize().to_upper(), str(RELIC_SCANS[key]) + " Interact again to enter.", accent_color, 4.0)
		return { "ok": true, "relic": key }
	var check := can_enter()
	if not bool(check["ok"]):
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel", 0.02, -2.0)
		if HUDToastManager != null and HUDToastManager.has_method("show_banner"):
			HUDToastManager.show_banner("PATH CLOSED", str(check["reason"]), accent_color, 2.8)
		shrine_blocked.emit(str(check["reason"]))
		return check

	_is_entering = true
	if is_instance_valid(player):
		player.set_movement_locked(true)

	var id := Habitat.species_at(chamber_scene_path)
	if perform_scene_change and is_instance_valid(player) and not id.is_empty():
		var trail := Habitat.new()
		if not await trail.explore(self, id):
			if is_instance_valid(player): player.set_movement_locked(false)
			_is_entering = false
			return { "ok": false, "reason": "left_trail" }

	var current_scene_path := ""
	if is_inside_tree() and get_tree() != null and get_tree().current_scene != null:
		current_scene_path = get_tree().current_scene.scene_file_path
	var doorstep := global_position + exit_tile_offset
	if is_instance_valid(player) and not player._is_dismount_point_clear(doorstep, [player.get_rid()]):
		doorstep = player.global_position
	GameState.set_last_building_exit(
		current_scene_path,
		doorstep,
		Vector2.DOWN,
		sanctuary_id,
		false
	)

	if AudioManager != null:
		AudioManager.play_sfx("door_slide", 0.02, -1.0)
	shrine_entered.emit(sanctuary_id, chamber_scene_path)

	if perform_scene_change and not chamber_scene_path.is_empty():
		await GameState.transition_to_scene(chamber_scene_path, "", fade_duration)
	else:
		if is_instance_valid(player):
			player.set_movement_locked(false)
	_is_entering = false
	return { "ok": true, "sanctuary_id": sanctuary_id, "chamber_scene_path": chamber_scene_path }


func _draw() -> void:
	var captured := GameState.is_legendary_captured(sanctuary_id)
	var pulse := 0.55 + 0.45 * sin(_anim_t * 3.8)
	var col_main := accent_color.darkened(0.45) if captured else accent_color
	# Carved basalt monolith arch + glowing portal
	draw_rect(Rect2(-18.0, -30.0, 36.0, 36.0), Color(0.10, 0.11, 0.16, 0.98), true)
	draw_rect(Rect2(-18.0, -30.0, 36.0, 36.0), col_main, false, 1.5)
	draw_rect(Rect2(-10.0, -18.0, 20.0, 24.0), Color(col_main.r, col_main.g, col_main.b, 0.22 + (0.0 if captured else 0.22 * pulse)), true)
	draw_rect(Rect2(-10.0, -18.0, 20.0, 24.0), secondary_color if not captured else col_main, false, 1.0)
	if not captured:
		draw_circle(Vector2(0.0, -24.0), 3.0 + pulse * 1.2, Color(secondary_color.r, secondary_color.g, secondary_color.b, 0.85))
