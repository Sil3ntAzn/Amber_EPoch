class_name BogstiltApricornWorkshop
extends HubInteriorBase

## Bonus Stop 1: Apricorn & Shell Workshop (res://scenes/interiors/BogstiltApricornWorkshop.tscn).
## Single stilt-house interior in Bogstilt housing Artisan Kurtis (ApricornCraftShopPopup).

signal workbench_opened

var crafter_npc: StaticBody2D = null


func _ready() -> void:
	interior_id = "bogstilt_apricorn_workshop"
	zone_id = "bogstilt_apricorn_workshop"
	display_name = "APRICORN & SHELL WORKSHOP"
	habitat_subtitle = "BOGSTILT • APRICORN BALL CRAFTER"
	habitat_id = "amber_canopy"
	room_size = Vector2(256, 184)
	wall_thickness = 34.0
	floor_primary = Color("#3F3022")
	floor_secondary = Color("#4B3928")
	wall_color = Color("#241F1A")
	trim_bronze = Color("#B8894A")
	accent_gold = Color("#FFBE3B")
	allow_follower = true
	super._ready()


func _draw_room_architecture(canvas: CanvasItem, rect: Rect2, anim_time: float) -> void:
	super._draw_room_architecture(canvas, rect, anim_time)
	# Marsh-reed woven workshop mat
	canvas.draw_rect(Rect2(-58, -14, 116, 62), Color("#364D34"), true)
	canvas.draw_rect(Rect2(-54, -10, 108, 54), Color("#78A856"), false, 1.0)
	# Twin stilt-house marsh windows on north wall
	for wx: float in [-76.0, 52.0]:
		canvas.draw_rect(Rect2(wx, rect.position.y + 8, 24, 18), Color("#264A4E"), true)
		canvas.draw_rect(Rect2(wx, rect.position.y + 8, 24, 18), Color("#C49450"), false, 1.0)
		canvas.draw_line(Vector2(wx + 12, rect.position.y + 8), Vector2(wx + 12, rect.position.y + 26), Color("#5E4326"), 1.0)


func _populate_interior() -> void:
	add_hub_prop("ApricornWorkbench", Vector2(0, -28), Vector2(68, 18), "apricorn_bench", "APRICORN BENCH", open_apricorn_crafter)
	add_hub_prop("ApricornGroveBasket", Vector2(-62, -16), Vector2(22, 16), "supply_crate", "DAILY APRICORN BASKET", claim_daily_apricorn_basket)
	crafter_npc = add_hub_npc("ArtisanKurtis", Vector2(0, -48), "apricorn_artisan", Vector2.DOWN, "ARTISAN KURTIS", open_apricorn_crafter)
	add_hub_prop("WorkshopLanternW", Vector2(-96, 18), Vector2(16, 14), "brazier", "")
	add_hub_prop("WorkshopLanternE", Vector2(96, 18), Vector2(16, 14), "brazier", "")


func claim_daily_apricorn_basket(_actor: OverworldPlayer = null) -> void:
	if GameState == null:
		return
	var today := Time.get_date_string_from_system()
	var last_day := str(GameState.get_flag("bogstilt_apricorn_basket_day", ""))
	if last_day == today:
		show_dialogue("APRICORN GROVE BASKET", PackedStringArray([
			"You already gathered today's fresh Apricorn harvest! You can also buy extra Apricorns directly at Artisan Kurtis's workbench.",
		]))
		return
	for apri_id in OrbArtisan.APRICORN_TYPES.keys():
		GameState.bag[str(apri_id)] = int(GameState.bag.get(str(apri_id), 0)) + 2
	GameState.set_flag("bogstilt_apricorn_basket_day", today, true)
	if AudioManager != null:
		AudioManager.play_jingle("item_get")
	show_dialogue("APRICORN GROVE BASKET", PackedStringArray([
		"Gathered 2 of each of the 7 Bogstilt Apricorns (White, Red, Blue, Black, Pink, Green & Yellow)!",
		"Bring them to Artisan Kurtis's Workbench to forge specialty Apricorn Balls!",
	]))


func open_apricorn_crafter(_actor: OverworldPlayer = null) -> ApricornCraftShopPopup:
	workbench_opened.emit()
	var popup := ApricornCraftShopPopup.new()
	open_modal(popup)
	return popup
