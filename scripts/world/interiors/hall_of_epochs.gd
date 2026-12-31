class_name HallOfEpochsInterior
extends HubInteriorBase

## Bonus Stop 2: Hall of Epochs (res://scenes/interiors/HallOfEpochs.tscn).
## Side wing off Archivist Basil's Kindle Museum hall displaying all 10 Triple Fusion Boss
## Trophy Room plaques (TrophyPlaqueModal.tscn) and the centerpiece Grand Accord Pedestal.

signal plaque_inspected(boss_id: String)
signal grand_accord_inspected(seals_earned: int)

const TROPHY_PLAQUE_MODAL_PATH: String = "res://ui/TrophyPlaqueModal.tscn"
const BOSS_ORDER: Array[String] = [
	"fossil_triple_apex",
	"kindle_tri_starter",
	"zapmolcuno",
	"enraicune",
	"regiregi",
	"mewlebichi",
	"mewdeosect",
	"paldiatina",
	"kyodonquaza",
	"zekyushiram",
]

var plaque_nodes: Dictionary = {}
var grand_pedestal: StaticBody2D = null
var curator_npc: StaticBody2D = null


func _ready() -> void:
	interior_id = "hall_of_epochs"
	zone_id = "hall_of_epochs"
	display_name = "HALL OF EPOCHS"
	habitat_subtitle = "KINDLE MUSEUM • TROPHY WING & ACCORD PEDESTAL"
	habitat_id = "chrono_ossuary"
	room_size = Vector2(368, 240)
	wall_thickness = 40.0
	floor_primary = Color("#2C292F")
	floor_secondary = Color("#36323A")
	wall_color = Color("#1B181E")
	trim_bronze = Color("#C8964E")
	accent_gold = Color("#FFBE3B")
	allow_follower = true
	super._ready()


func _draw_room_architecture(canvas: CanvasItem, rect: Rect2, anim_time: float) -> void:
	super._draw_room_architecture(canvas, rect, anim_time)
	# Royal crimson runner carpet leading from south museum doorway to Grand Accord Pedestal
	canvas.draw_rect(Rect2(-20, -24, 40, 144), Color("#62202A"), true)
	canvas.draw_rect(Rect2(-22, -26, 44, 146), Color("#C8964E"), false, 1.0)
	# Bronze dais under the Grand Accord Pedestal
	canvas.draw_circle(Vector2(0, 6), 34.0, Color("#241F26"))
	canvas.draw_arc(Vector2(0, 6), 34.0, 0.0, TAU, 36, Color("#FFBE3B"), 2.0)
	var glow := 0.55 + 0.35 * sin(anim_time * 3.0)
	canvas.draw_arc(Vector2(0, 6), 24.0, 0.0, TAU, 32, Color(1.0, 0.84, 0.32, glow), 1.0)


func _populate_interior() -> void:
	plaque_nodes.clear()
	# 10 Trophy Room Plaques arranged cleanly across the North (6) and Side (4) gallery walls
	var positions: Array[Vector2] = [
		Vector2(-136, -64), Vector2(-82, -64), Vector2(-28, -64),
		Vector2(28, -64),   Vector2(82, -64),  Vector2(136, -64),
		Vector2(-150, -14), Vector2(-150, 38),
		Vector2(150, -14),  Vector2(150, 38),
	]
	for i in range(mini(BOSS_ORDER.size(), positions.size())):
		var bid := BOSS_ORDER[i]
		var rec: Dictionary = GameState.get_triple_boss_record(bid) if GameState != null else {}
		var cleared := bool(rec.get("cleared", false))
		var kind := "plaque_lit" if cleared else "plaque_locked"
		var short_lbl := "#%d" % (i + 1)
		var bid_copy := bid
		var node := add_hub_prop(
			"TrophyPlaque_%s" % bid,
			positions[i],
			Vector2(24, 20),
			kind,
			short_lbl,
			func(_a: OverworldPlayer = null) -> void: inspect_trophy_plaque(bid_copy)
		)
		plaque_nodes[bid] = node

	# Centerpiece Grand Accord Pedestal
	grand_pedestal = add_hub_prop("GrandAccordPedestal", Vector2(0, 4), Vector2(40, 28), "grand_pedestal", "GRAND ACCORD", inspect_grand_accord_pedestal)

	# Curator Jules Aide welcoming visitors inside the Hall of Epochs side wing
	curator_npc = add_hub_npc("HallCuratorMina", Vector2(-56, 48), "aurora", Vector2.RIGHT, "CURATOR MINA", _talk_to_curator)


func inspect_trophy_plaque(boss_id: String) -> void:
	plaque_inspected.emit(boss_id)
	if ResourceLoader.exists(TROPHY_PLAQUE_MODAL_PATH):
		var ps := ResourceLoader.load(TROPHY_PLAQUE_MODAL_PATH) as PackedScene
		if ps != null:
			var modal := ps.instantiate()
			open_modal(modal)
			if modal.has_method("open_for_boss"):
				modal.call("open_for_boss", boss_id)
			return
	var rec: Dictionary = GameState.get_triple_boss_record(boss_id) if GameState != null else {}
	var cleared := bool(rec.get("cleared", false))
	show_dialogue("TROPHY PLAQUE", PackedStringArray([
		"%s — %s" % [boss_id.replace("_", " ").to_upper(), "ACCORD SEAL EARNED!" if cleared else "UNCLAIMED — DEFEAT THIS 3-HEAD BOSS TO CLAIM ITS SEAL."],
	]))


func inspect_grand_accord_pedestal(_actor: OverworldPlayer = null) -> void:
	var earned := 0
	if GameState != null:
		for bid in BOSS_ORDER:
			if bool(GameState.get_triple_boss_record(bid).get("cleared", false)):
				earned += 1
	grand_accord_inspected.emit(earned)
	if earned >= 10 and GameState != null:
		var reward := GameState.claim_grand_accord_pedestal_reward(false)
		if bool(reward.get("claimed_now", false)):
			show_dialogue("GRAND ACCORD PEDESTAL", PackedStringArray([
				"ACCORD SEALS: 10 / 10 — THE ETERNAL AMBER FLAME IGNITES!",
				"Claimed the Grand Accord Crown and 50 Relic Shards!",
			]))
			return
		show_dialogue("GRAND ACCORD PEDESTAL", PackedStringArray([
			"ACCORD SEALS: 10 / 10 — THE ETERNAL AMBER FLAME BURNS BRIGHT!",
			"Your mastery over all ten Triple Fusion bosses is forever inscribed in the Hall of Epochs.",
		]))
		return
	show_dialogue("GRAND ACCORD PEDESTAL", PackedStringArray([
		"ACCORD SEALS LIT: %d / 10." % earned,
		"Defeat all 10 Triple Fusion 3-Head Bosses across the Kindle Isles to ignite the Eternal Amber Flame!",
	]))


func _talk_to_curator(_actor: OverworldPlayer = null) -> void:
	show_dialogue("CURATOR MINA", PackedStringArray([
		"Welcome to the Hall of Epochs—Archivist Basil's proudest wing of Kindle Museum!",
		"Inspect any of the 10 carved-bronze wall plaques to review your fastest clears, winning parties, or start a rematch.",
	]))
