class_name ExtinctionManager
extends RefCounted

## Extinction Mode (One-Life Permadeath & Obsidian Ossuary Memorial) Manager
## (res://scripts/core/ExtinctionManager.gd).
##
## Rules enforced when GameState.is_extinction_mode == true:
##  - Any player creature reduced to 0 HP is permanently marked `fallen = true` (`is_extinct = true`),
##    moved out of active party AND purged from AmberBox storage.
##  - Automatically inscribes each fallen partner onto the Obsidian Ossuary stone monument
##    with species sprite ID, nickname, level, fallen location, and opponent of defeat.
##  - Provides reusable crimson-bronze Extinction HUD badge & Save Card accent helpers
##    built strictly from res://assets/ui/paleo_tech/btn_crimson_bronze.png (TEXTURE_FILTER_NEAREST).


static func is_active() -> bool:
	return GameState != null and GameState.is_extinction_mode


static func mark_creature_fallen(
	party_index: int,
	fallen_zone: String = "",
	defeated_by: String = "",
	battle_context: Dictionary = {},
	auto_save: bool = true
) -> Dictionary:
	## Permanently marks a 0-HP party partner as `fallen = true`, removes it from party & AmberBox,
	## and inscribes it onto the Obsidian Ossuary memorial ledger.
	if not is_active():
		return { "ok": false, "reason": "not_extinction_mode" }
	if GameState.is_simulated_battle(battle_context):
		return { "ok": false, "reason": "simulated_battle" }
	if party_index < 0 or party_index >= GameState.party.size():
		return { "ok": false, "reason": "invalid_party_index" }

	var mon: Dictionary = GameState.party[party_index] as Dictionary
	var sp_id := str(mon.get("species_id", "kindlony")).strip_edges().to_lower()
	var nickname := str(mon.get("display_name", sp_id.capitalize()))
	var lv := clampi(int(mon.get("level", 1)), 1, GameState.MAX_LEVEL)
	var zone_key := fallen_zone.strip_edges()
	if zone_key.is_empty():
		zone_key = str(battle_context.get("habitat_id", GameState.current_zone_id)).strip_edges()
	if zone_key.is_empty():
		zone_key = "Ochre Basin"
	var opp_name := defeated_by.strip_edges()
	if opp_name.is_empty():
		opp_name = str(battle_context.get("trainer_name", "")).strip_edges()
		if opp_name.is_empty() and battle_context.get("enemy_creature") is Dictionary:
			var ec: Dictionary = battle_context["enemy_creature"] as Dictionary
			opp_name = "Wild %s" % str(ec.get("display_name", str(ec.get("species_id", "Apex")).capitalize()))
		if opp_name.is_empty():
			opp_name = "Wild Mesozoic Encounter"

	var uid := str(mon.get("uid", "%s_%d_%s_%d" % [sp_id, lv, nickname, Time.get_unix_time_from_system()]))
	mon["hp"] = 0
	mon["fallen"] = true
	mon["is_extinct"] = true

	var record: Dictionary = {
		"uid": uid,
		"species_id": sp_id,
		"display_name": nickname,
		"level": lv,
		"fallen_zone": zone_key,
		"defeated_by": opp_name,
		"is_shiny": bool(mon.get("is_shiny", false)),
		"fallen": true,
		"is_extinct": true,
		"recorded_at_unix": int(Time.get_unix_time_from_system()),
	}

	# Inscribe onto Obsidian Ossuary memorial ledger (deduplicated by uid)
	var already := false
	for existing in GameState.extinction_memorial:
		if str(existing.get("uid", "")) == uid:
			existing["defeated_by"] = opp_name
			existing["fallen"] = true
			existing["is_extinct"] = true
			already = true
			break
	if not already:
		GameState.extinction_memorial.append(record)
		GameState.extinction_memorial_added.emit(record.duplicate(true))

	# Permanently remove fallen creature from active party AND ensure no duplicate lingers in AmberBox
	GameState.party.remove_at(party_index)
	_purge_fallen_from_storage(uid)
	GameState.party_changed.emit()

	if auto_save:
		GameState.save_game()
	return { "ok": true, "record": record, "memorial_count": GameState.extinction_memorial.size() }


static func _purge_fallen_from_storage(uid: String) -> void:
	if GameState == null or uid.is_empty():
		return
	for i in range(GameState.storage_box.size() - 1, -1, -1):
		var entry: Dictionary = GameState.storage_box[i]
		if str(entry.get("uid", "")) == uid or bool(entry.get("fallen", false)) or bool(entry.get("is_extinct", false)):
			GameState.storage_box.remove_at(i)


static func get_memorial_records() -> Array[Dictionary]:
	if GameState == null:
		return []
	var out: Array[Dictionary] = []
	for rec in GameState.extinction_memorial:
		if rec is Dictionary:
			out.append((rec as Dictionary).duplicate(true))
	return out


static func build_crimson_hud_badge(compact: bool = false) -> PanelContainer:
	## Crimson-bronze accent badge using btn_crimson_bronze.png so Extinction runs are unmistakable.
	var pill := PanelContainer.new()
	pill.name = "ExtinctionCrimsonHudBadge"
	pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze", 6.0, 2.0, 6.0, 2.0))
	var lbl := Label.new()
	var fallen_cnt := GameState.extinction_memorial.size() if GameState != null else 0
	lbl.text = ("☠ EXTINCTION · %d FALLEN" % fallen_cnt) if not compact else ("☠ EXTINCTION (%d)" % fallen_cnt)
	lbl.add_theme_font_override("font", MesozoicUIStyle.get_title_font())
	lbl.add_theme_font_size_override("font_size", 5)
	lbl.add_theme_color_override("font_color", Color("#FFE0D2"))
	pill.add_child(lbl)
	return pill
