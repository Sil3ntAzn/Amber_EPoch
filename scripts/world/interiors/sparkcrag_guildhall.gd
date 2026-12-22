class_name SparkcragGuildhall
extends HubInteriorBase

## Building 2: Sparkcrag Guildhall (res://scenes/interiors/SparkcragGuildhall.tscn).
## Warm timber-and-obsidian workshop anchored in Sparkcrag next to the Fuse Crucible courtyard:
##  - Elder Kael (Move Relearner): MoveRelearnerModal for party level-up movesets.
##  - Sera (Relic & Plate Appraiser): RelicPlateAppraiserModal for Held Relics & all 17 Arceus Plates
##    with live MultitypeHelper Type + Judgment 3-color palette preview.
##  - Bram (Name Rater): NameRaterModal for renaming any caught party member.

signal utility_opened(service_id: String)

var elder_kael_npc: StaticBody2D = null
var sera_npc: StaticBody2D = null
var bram_npc: StaticBody2D = null
var rotom_catalog: RotomCatalog = null
var tuning_bench: StaticBody2D = null


func _ready() -> void:
	interior_id = "sparkcrag_guildhall"
	zone_id = "sparkcrag_guildhall"
	display_name = "SPARKCRAG GUILDHALL"
	habitat_subtitle = "SPARKCRAG • MOVE, RELIC & NAME SERVICES"
	habitat_id = "obsidian_badlands"
	room_size = Vector2(352, 224)
	wall_thickness = 38.0
	floor_primary = Color("#3D2B20")
	floor_secondary = Color("#483326")
	wall_color = Color("#1F1A22")
	trim_bronze = Color("#C49450")
	accent_gold = Color("#FFBE3B")
	allow_follower = true
	super._ready()


func _draw_room_architecture(canvas: CanvasItem, rect: Rect2, anim_time: float) -> void:
	# Warm timber plank floor + dark obsidian perimeter trim
	canvas.draw_rect(rect, floor_primary, true)
	var plank_y := rect.position.y + wall_thickness
	var row := 0
	while plank_y < rect.end.y:
		var col := floor_primary if row % 2 == 0 else floor_secondary
		canvas.draw_rect(Rect2(rect.position.x, plank_y, rect.size.x, minf(12.0, rect.end.y - plank_y)), col, true)
		canvas.draw_line(Vector2(rect.position.x, plank_y), Vector2(rect.end.x, plank_y), Color("#2A1D16"), 1.0)
		plank_y += 12.0
		row += 1
	# Obsidian back wall & timber rafters
	canvas.draw_rect(Rect2(rect.position, Vector2(rect.size.x, wall_thickness)), wall_color, true)
	canvas.draw_rect(Rect2(rect.position.x, rect.position.y + wall_thickness - 4, rect.size.x, 4), trim_bronze, true)
	for beam_x: float in [-112.0, -36.0, 36.0, 112.0]:
		canvas.draw_rect(Rect2(beam_x - 3, rect.position.y, 6, wall_thickness), Color("#3A271B"), true)
	# Woven amber workshop rug in center
	canvas.draw_rect(Rect2(-56, -8, 112, 68), Color("#5E2A22"), true)
	canvas.draw_rect(Rect2(-52, -4, 104, 60), Color("#D49B34"), false, 1.0)
	canvas.draw_rect(Rect2(-18, 56, 36, 56), Color("#6E2822"), true)
	# Hearth glow along center back wall
	var glow := 0.55 + 0.30 * sin(anim_time * 4.2)
	canvas.draw_rect(Rect2(-24, rect.position.y + 8, 48, 22), Color("#151118"), true)
	canvas.draw_rect(Rect2(-18, rect.position.y + 14, 36, 12), Color(1.0, 0.54, 0.16, glow), true)
	canvas.draw_rect(rect, trim_bronze, false, 2.0)
	# South exit mat
	var mat_rect := Rect2(-22, rect.end.y - 12, 44, 12)
	canvas.draw_rect(mat_rect, Color("#7A2828"), true)
	canvas.draw_rect(mat_rect.grow(-2), Color("#FFBE3B"), false, 1.0)


func _populate_interior() -> void:
	# 1. Left Station — Elder Kael (Move Relearner)
	add_hub_prop("ScrollDeskWest", Vector2(-104, -36), Vector2(58, 16), "desk", "MOVE RELEARNER", open_move_relearner)
	elder_kael_npc = add_hub_npc("ElderKael", Vector2(-104, -56), "campfire_lorekeeper", Vector2.DOWN, "ELDER KAEL", open_move_relearner)

	# 2. Center Station — Sera (Relic & Plate Appraiser)
	add_hub_prop("ObsidianAnvilCenter", Vector2(0, -46), Vector2(56, 16), "anvil", "RELICS & PLATES", open_relic_plate_appraiser)
	sera_npc = add_hub_npc("AppraiserSera", Vector2(0, -66), "sera", Vector2.DOWN, "SERA", open_relic_plate_appraiser)

	# 3. Right Station — Bram (Name Rater)
	add_hub_prop("CalligraphyDeskEast", Vector2(104, -36), Vector2(58, 16), "desk", "NAME RATER", open_name_rater)
	bram_npc = add_hub_npc("NameRaterBram", Vector2(104, -56), "relic_appraiser", Vector2.DOWN, "BRAM", open_name_rater)

	# 4. Sparkcrag Rotom Catalog & Appliance Crate (West Alcove) + Competitive Tuning Bench (East Alcove)
	rotom_catalog = RotomCatalog.new()
	rotom_catalog.name = "SparkcragRotomCatalog"
	rotom_catalog.position = Vector2(-118, 44)
	rotom_catalog.rotom_form_changed.connect(_on_rotom_form_changed)
	ysort_entities.add_child(rotom_catalog)

	tuning_bench = add_hub_prop("GuildhallTuningBench", Vector2(118, 44), Vector2(36, 18), "anvil", "TUNING BENCH", open_tuning_shop)

	# 5. Warm workshop lantern braziers
	add_hub_prop("GuildBrazierW", Vector2(-148, 28), Vector2(16, 14), "brazier", "")
	add_hub_prop("GuildBrazierE", Vector2(148, 28), Vector2(16, 14), "brazier", "")

	# 6. Visiting Guildhall Artisans & Mascot Ankylith bringing the craftsman hall to life!
	var milo := add_hub_npc("GuildVisitorMilo", Vector2(-74, 42), "scout_male", Vector2.LEFT, "ROTOM FAN", func(_p: OverworldPlayer = null) -> void:
		show_dialogue("GUILD APPRENTICE MILO", PackedStringArray([
			"Check out that antique Appliance Crate on the west side! If you have a Rotom, you can switch it into Wash, Heat, Frost, Fan, or Mow Form right here!",
		]))
	)
	milo.set("enable_stroll", true)
	milo.set("stroll_axis", Vector2.DOWN)
	milo.set("stroll_dist_px", 14.0)
	var gnia := add_hub_npc("GuildScholarNia", Vector2(74, 42), "villager_botanist", Vector2.RIGHT, "SCHOLAR", func(_p: OverworldPlayer = null) -> void:
		show_dialogue("GUILD SCHOLAR NIA", PackedStringArray([
			"The East Tuning Bench lets you bottle-cap IVs, swap Nature Mints, and fine-tune Abilities before entering the Battle Colosseum or Geyserwind Hall!",
		]))
	)
	gnia.set("enable_stroll", true)
	gnia.set("stroll_axis", Vector2.DOWN)
	gnia.set("stroll_dist_px", 14.0)
	var guild_pet := AmbientTownCreature.new()
	guild_pet.name = "GuildMascotAnkylith"
	guild_pet.species_id = "ankylith"
	guild_pet.display_name = "Forge Ankylith"
	guild_pet.behavior = "nap"
	guild_pet.sprite_height_m = 0.82
	guild_pet.position = Vector2(36.0, 62.0)
	guild_pet.flavor_lines = PackedStringArray([
		"The Guildhall's sturdy Ankylith naps happily near the obsidian anvil, keeping its tail-club warm by the bronze braziers!",
	])
	ysort_entities.add_child(guild_pet)
	_hub_ambient_creatures.append(guild_pet)


func _on_rotom_form_changed(party_index: int, _new_species_id: String) -> void:
	if party_index == 0 and is_instance_valid(follower):
		follower.sync_with_lead_party_member()


func open_tuning_shop(_actor: OverworldPlayer = null) -> GuildhallTuningModal:
	utility_opened.emit("tuning_shop")
	var modal := GuildhallTuningModal.new()
	modal.tuning_applied.connect(func(_iid: String, p_idx: int) -> void:
		if p_idx == 0 and is_instance_valid(follower):
			follower.sync_with_lead_party_member()
	)
	open_modal(modal)
	return modal


func open_move_relearner(_actor: OverworldPlayer = null) -> MoveRelearnerModal:
	utility_opened.emit("move_relearner")
	var modal := MoveRelearnerModal.new()
	open_modal(modal)
	return modal


func open_relic_plate_appraiser(_actor: OverworldPlayer = null) -> RelicPlateAppraiserModal:
	utility_opened.emit("relic_plate_appraiser")
	var modal := RelicPlateAppraiserModal.new()
	open_modal(modal)
	return modal


func open_name_rater(_actor: OverworldPlayer = null) -> NameRaterModal:
	utility_opened.emit("name_rater")
	var modal := NameRaterModal.new()
	open_modal(modal)
	return modal
