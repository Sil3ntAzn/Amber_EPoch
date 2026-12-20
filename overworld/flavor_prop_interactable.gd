class_name FlavorPropInteractable
extends StaticBody2D

## Reusable Pokémon-style Everyday Prop Interactable for Bookshelves, Game Consoles,
## Story-Reactive TVs, Prehistoric Aquariums, and Framed Posters.
## Displays a sleek 1-line Gen 5 obsidian-and-amber dialogue toast on [E] press.

signal prop_inspected(prop_kind: String, line_text: String)

const BOOKSHELF_TIPS: PackedStringArray = [
	"Type Matchup Chart: Fire melts Grass & Ice, Water douses Fire & Rock, and Grass grounds Water & Earth — build a balanced team!",
	"Pokérus (Amber-Strain): A rare beneficial micro-flora that permanently doubles EV & Dojo stat gains — even after it cures!",
	"Shaking Grass Guide: Watch for rustling golden-tinted tall grass! It holds rarer species, higher EXP yields, and 4x Shiny odds!",
	"Field Note: Press [G] or Right-Click in battle for a 0.5s Guard — a Manual Parry resets Guard cooldown to 0s!",
	"Tactical Manual: Press [SPACE] to Dodge incoming beams & projectiles with 0.28s of i-frames (1.5s cooldown).",
	"Botany Journal: Harvested Berry Trees sprout fresh fruit after 3 battles, 10 minutes, or a cozy nap in bed!",
	"Relic Guide: Equip Oran-Sap, Amber-Sitrus, or Swift-Salac Berries in your Bag to trigger them automatically in PB Ranked combat.",
	"Doubles Tip: In 2v2 battles, press [Q] to swap partner focus and [E] to lock onto a different opponent mid-fight!",
	"Paleo-Archive: Holding a Cinder-Pecha Berry cures Burn or Poison the instant it strikes — no turn wasted.",
	"Trainer Etiquette: Take a breather on any wooden park bench — your partner dinosaur loves sitting right beside you!",
]

const FRIDGE_BLURBS: PackedStringArray = [
	"Packed with chilled Oran-Sap juice, pickled cycad shoots, and Mom's emergency trail rations!",
	"A neat row of glass amber-honey jars sits beside fresh Basalt Haven berries. Everything smells crisp and sweet.",
]

const STOVE_POT_BLURBS: PackedStringArray = [
	"Smells like roasted sweet-berries and stew! Warm steam curls gently toward the hearth chimney.",
	"A hearty Triassic root-and-berry stew is simmering softly over low embers — Mom's secret recipe!",
]

const PLUSHIES_BLURBS: PackedStringArray = [
	"Hand-stitched plushies of Kindlony, Finnyx, and Cycylo! You've lined them up on this shelf ever since you were little.",
	"Your favorite Mesozoic starter plushies sit neatly in a row — soft felt scales and tiny button eyes!",
]

const COAT_RACK_BLURBS: PackedStringArray = [
	"Trail cloaks, a rain-slicked amber poncho, and muddy hiking boots — ready for any Kindle Isles expedition!",
	"A sturdy umbrella stand and weathered field satchel rest by the door, dusted with warm Basalt Haven ash.",
]

const AMBER_SHOWCASE_BLURBS: PackedStringArray = [
	"Inside the crystal-clear resin rests a pristine Triassic ammonite — Prof. Von Valencius says Primal Awakening echoes this exact resonance!",
	"The brass plaque reads: 'Triassic Basin Core Sample #01 — Amber Grid harmonics bridge Triassic, Jurassic, and Cretaceous habitats.'",
]

const MICROSCOPE_BLURBS: PackedStringArray = [
	"Peering through the brass lens reveals shimmering golden pollen cells pulsing inside raw amber sap — fossil DNA preserved for eons!",
	"Lab Note beside the vat: 'Gentle amber extraction stabilizes revived fossils without straining their elemental Type affinity.'",
]

const FOSSIL_TABLE_BLURBS: PackedStringArray = [
	"Fine horsehair brushes, a steel rock hammer, and half-cleaned basalt nodules sit ready for gentle fossil preparation.",
	"A margin note reads: 'Fire melts Grass & Ice, Water douses Fire & Rock, Grass grounds Water & Earth — even ancient species obey nature's triangle!'",
]

const STUDY_DESK_BLURBS: PackedStringArray = [
	"Prof. Von Valencius's mahogany desk is piled with Kindle Isles migration maps, reading spectacles, and half-finished Primal Awakening notes.",
	"An open leather journal reads: 'Watch the border between habitats — rare Weather & Honey-Tree species only emerge when the island's rhythm shifts.'",
]

const BLUEPRINTS_BLURBS: PackedStringArray = [
	"Sketches for an Acro-Hop suspension spring! Master Cog's red ink reads: 'Press [SPACE] while riding to hop boulders & puddles!'",
	"A folded schematic of the Amber-Drive gear train — the central Sprocket slot is circled three times with 'HIGH-TORQUE ALLOY!'",
]

const DISPLAY_BIKE_BLURBS: PackedStringArray = [
	"A gleaming Amber-Drive Paleo-Bike perched on an oak showroom dais — featherweight forged basalt frame and golden-amber dynamo hubs!",
	"The painted price tag jokingly reads '₽1,000,000 (Or 1 Recovered Sprocket — Inquire With Master Cog!)'.",
]

const SPINNING_GEARS_BLURBS: PackedStringArray = [
	"CLINK-WHIRR! You nudge the brass amber-gear contraption — tiny golden sparks crackle as the flywheel spins up smoothly!",
	"Interlocking bronze cogs hum in steady rhythm, testing tension springs for Master Cog's next Paleo-Bike prototype.",
]

const CHALKBOARD_BLURBS: PackedStringArray = [
	"Tactical Chalkboard — Type Triangle: Fire beats Grass, Grass beats Water, Water beats Fire. Always pair coverage moves before challenging an Apex Trial!",
	"EV & Pokérus Drill Notes: Sparring in the Dojo builds permanent EV stat growth — creatures carrying Amber-Strain Pokérus gain 2x EVs from every drill!",
]

const TRAINING_DUMMY_BLURBS: PackedStringArray = [
	"A straw-wrapped oak sparring dummy scarred with claw marks, ember scorches, and frost rime from countless Dojo drills!",
	"Dojo Rule #1: Time your Guard [G] on impact for a 0s-cooldown Manual Parry, then punish during the opponent's recovery window.",
]

const APEX_BANNERS_BLURBS: PackedStringArray = [
	"Woven crimson-and-gold banners honoring the Kindle Isles Apex Wardens — each embroidered crest represents mastery of a prehistoric era.",
	"The central honor crest gleams warmly under the lanterns: 'Strength tempers instinct; timing conquers force.'",
]

const TEA_KETTLE_BLURBS: PackedStringArray = [
	"A copper kettle simmers with spiced Oran-Sap & ginger berry-tea — fragrant steam keeps sparring trainers sharp and hydrated!",
	"Stacked cotton towels and warm ceramic cups line the hydration bench beside the tatami edge.",
]

const MART_ORBS_BLURBS: PackedStringArray = [
	"Color-coded Pokéballs gleam behind glass — Classic Poké Balls, high-seal Great Balls, Ultra Balls, and tuned Amber Balls for prehistoric natives!",
	"Display Card: 'Weaken wild targets or trigger a status condition before throwing a Pokéball for maximum catch chance.'",
]

const MART_MEDICINE_BLURBS: PackedStringArray = [
	"Rows of Potions, Super Potions, Golden Revives, and wooden crates overflowing with crisp Oran-Sap and Amber-Sitrus Berries!",
	"Shop Tip: Held Berries consume automatically in real-time PB Ranked combat when HP drops below 50%.",
]

const MART_GEAR_BLURBS: PackedStringArray = [
	"Rugged expedition packs, glowing Amber Lures for shiny & rare scouting, Repel canisters, and waterproof trail rolls!",
	"Field Notice: Stock up on Mulch & Honey at Basalt Haven's Botany Stall before heading deep into Route 1 and Canopy Basin.",
]

const CONSOLE_BLURBS: PackedStringArray = [
	"A sleek Paleo-Switch resting by the lamp! 'Fossil Fighters DX' is paused right outside the Triassic Championship.",
	"Your handheld console glows softly — your high score in Amber Rush is still holding strong!",
]

const AQUARIUM_OBSERVATIONS: PackedStringArray = [
	"A lively Finnyx glides in smooth figure-eights beside an armored Devonian coelacanth and glowing sea-ferns.",
	"A spiral-shelled ammonite taps gently against the glass as shimmering air bubbles drift up toward the 2F balcony.",
	"Crystal-clear seawater hums with warm amber filtration — the prehistoric reef fish dart away whenever you wave!",
]

@export_enum(
	"bookshelf", "console", "tv", "aquarium", "poster",
	"fridge", "stove_pot", "plushies", "coat_rack",
	"amber_showcase", "microscope", "fossil_table", "study_desk",
	"blueprints", "display_bike", "spinning_gears",
	"chalkboard", "training_dummy", "apex_banners", "tea_kettle",
	"mart_orbs", "mart_medicine", "mart_gear",
	"custom"
) var prop_kind: String = "bookshelf"
@export var speaker_title: String = ""
@export var custom_lines: PackedStringArray = PackedStringArray()
@export var collider_size: Vector2 = Vector2(24.0, 14.0)
@export var accent_color: Color = Color(1.0, 0.78, 0.24)
@export var pixel_font: Font
@export var draw_2d_prop: bool = false

var _col: CollisionShape2D = null
var _banner_layer: CanvasLayer = null
var _cycle_idx: int = 0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	collision_layer = 2
	collision_mask = 0
	if not is_in_group("interactables"):
		add_to_group("interactables")
	_cycle_idx = absi(str(name).hash()) % 8
	_ensure_collider()


func _ensure_collider() -> void:
	_col = get_node_or_null("CollisionShape2D") as CollisionShape2D
	if _col == null:
		_col = CollisionShape2D.new()
		_col.name = "CollisionShape2D"
		var shape := RectangleShape2D.new()
		shape.size = collider_size
		_col.shape = shape
		add_child(_col)


static func get_story_tv_bulletin() -> String:
	var weather_tag := ""
	if WeatherManager != null:
		match str(WeatherManager.current_weather):
			"tropical_rain": weather_tag = " [WEATHER: Tropical Rain sweeping the basin — watch for Monsoodon!]"
			"volcanic_ashfall": weather_tag = " [WEATHER: Volcanic Ashfall drifting from the caldera — Ashenmaw sighted!]"
			"amber_storm": weather_tag = " [WEATHER: Amber Storm crackling across the ridges — Fulgurops active!]"
			_: weather_tag = " [WEATHER: Clear golden skies across Basalt Haven & Route 1.]"
	if GameState == null:
		return "BREAKING NEWS: Seismic amber-lightning tremors detected across the Triassic Crater!" + weather_tag
	var outbreak: Dictionary = GameState.active_mass_outbreak if GameState.get("active_mass_outbreak") is Dictionary else {}
	if not outbreak.is_empty() and not str(outbreak.get("species_id", "")).is_empty():
		var sp_name := str(outbreak.get("species_name", str(outbreak.get("species_id", "")).capitalize()))
		var z_name := str(outbreak.get("zone_name", str(outbreak.get("zone_id", "Route 1")).replace("_", " ").capitalize()))
		return "OUTBREAK FLASH: A massive herd of %s was just spotted roaming %s — boosted Shiny odds reported!%s" % [sp_name, z_name, weather_tag]
	if GameState.is_prime_sovereign or bool(GameState.get_flag(GameState.StoryFlags.EPOCH_COUNCIL_CLEARED, false)):
		return "SPECIAL REPORT: Celebrations sweep the Kindle Isles as the new Champion opens ferries to the Fusion Archipelago!" + weather_tag
	if bool(GameState.get_flag(GameState.StoryFlags.PROJECT_KPG_STOPPED, false)):
		return "BREAKING NEWS: Project K-Pg's sky-rift has stabilized! Trainers are now marching toward the Epoch Citadel!" + weather_tag
	if GameState.get_current_story_act() >= 3:
		return "EMERGENCY BROADCAST: Team Talon conduits are surging near Stormcrest Highlands — stay alert, trainers!" + weather_tag
	if GameState.get_current_story_act() >= 2 or GameState.cleared_apex_trials.size() >= 2:
		return "ISLE NETWORK NEWS: Researchers in Canopy Basin report unusual amber-resonance spikes along the Jurassic skybridges." + weather_tag
	if GameState.cleared_apex_trials.size() >= 1:
		return "SPORTS DESK: A rookie from Basalt Haven just defeated Warden Taro's Triassic Trial in record PB Ranked time!" + weather_tag
	if bool(GameState.get_flag("starter_chosen", false)):
		return "KINDLE ISLES FORECAST: Warm tailwinds over Cycad Trail — ideal conditions for wild scouting & berry foraging!" + weather_tag
	return "BREAKING NEWS: Seismic amber-lightning tremors detected near Triassic Crater — Prof. Von Valencius urges caution!" + weather_tag


func resolve_next_line() -> String:
	match prop_kind:
		"bookshelf":
			var ln := BOOKSHELF_TIPS[_cycle_idx % BOOKSHELF_TIPS.size()]
			_cycle_idx += 1
			return ln
		"console":
			var ln := CONSOLE_BLURBS[_cycle_idx % CONSOLE_BLURBS.size()]
			_cycle_idx += 1
			return ln
		"tv":
			if GameState != null:
				GameState.set_flag(GameState.StoryFlags.ACT1_BEDROOM_TV_SEEN, true, false)
			return get_story_tv_bulletin()
		"aquarium":
			var ln := AQUARIUM_OBSERVATIONS[_cycle_idx % AQUARIUM_OBSERVATIONS.size()]
			_cycle_idx += 1
			return ln
		"fridge":
			var ln := FRIDGE_BLURBS[_cycle_idx % FRIDGE_BLURBS.size()]
			_cycle_idx += 1
			return ln
		"stove_pot":
			var ln := STOVE_POT_BLURBS[_cycle_idx % STOVE_POT_BLURBS.size()]
			_cycle_idx += 1
			return ln
		"plushies":
			var ln := PLUSHIES_BLURBS[_cycle_idx % PLUSHIES_BLURBS.size()]
			_cycle_idx += 1
			return ln
		"coat_rack":
			var ln := COAT_RACK_BLURBS[_cycle_idx % COAT_RACK_BLURBS.size()]
			_cycle_idx += 1
			return ln
		"amber_showcase":
			var ln := AMBER_SHOWCASE_BLURBS[_cycle_idx % AMBER_SHOWCASE_BLURBS.size()]
			_cycle_idx += 1
			return ln
		"microscope":
			var ln := MICROSCOPE_BLURBS[_cycle_idx % MICROSCOPE_BLURBS.size()]
			_cycle_idx += 1
			return ln
		"fossil_table":
			var ln := FOSSIL_TABLE_BLURBS[_cycle_idx % FOSSIL_TABLE_BLURBS.size()]
			_cycle_idx += 1
			return ln
		"study_desk":
			var ln := STUDY_DESK_BLURBS[_cycle_idx % STUDY_DESK_BLURBS.size()]
			_cycle_idx += 1
			return ln
		"blueprints":
			var ln := BLUEPRINTS_BLURBS[_cycle_idx % BLUEPRINTS_BLURBS.size()]
			_cycle_idx += 1
			return ln
		"display_bike":
			if PaleoBikeQuest.is_display_bike_stolen():
				return "The display dais is completely empty—only fresh skid marks from Team Talon's getaway!"
			var ln := DISPLAY_BIKE_BLURBS[_cycle_idx % DISPLAY_BIKE_BLURBS.size()]
			_cycle_idx += 1
			return ln
		"spinning_gears":
			var ln := SPINNING_GEARS_BLURBS[_cycle_idx % SPINNING_GEARS_BLURBS.size()]
			_cycle_idx += 1
			return ln
		"chalkboard":
			var ln := CHALKBOARD_BLURBS[_cycle_idx % CHALKBOARD_BLURBS.size()]
			_cycle_idx += 1
			return ln
		"training_dummy":
			var ln := TRAINING_DUMMY_BLURBS[_cycle_idx % TRAINING_DUMMY_BLURBS.size()]
			_cycle_idx += 1
			return ln
		"apex_banners":
			var ln := APEX_BANNERS_BLURBS[_cycle_idx % APEX_BANNERS_BLURBS.size()]
			_cycle_idx += 1
			return ln
		"tea_kettle":
			var ln := TEA_KETTLE_BLURBS[_cycle_idx % TEA_KETTLE_BLURBS.size()]
			_cycle_idx += 1
			return ln
		"mart_orbs":
			var ln := MART_ORBS_BLURBS[_cycle_idx % MART_ORBS_BLURBS.size()]
			_cycle_idx += 1
			return ln
		"mart_medicine":
			var ln := MART_MEDICINE_BLURBS[_cycle_idx % MART_MEDICINE_BLURBS.size()]
			_cycle_idx += 1
			return ln
		"mart_gear":
			var ln := MART_GEAR_BLURBS[_cycle_idx % MART_GEAR_BLURBS.size()]
			_cycle_idx += 1
			return ln
		"poster":
			if not custom_lines.is_empty():
				return custom_lines[0]
			return "A finely framed Mesozoic artwork celebrating the Kindle Isles."
		_:
			if not custom_lines.is_empty():
				var ln := custom_lines[_cycle_idx % custom_lines.size()]
				_cycle_idx += 1
				return ln
			return "You take a closer look — everything is neatly kept in its place."


func _resolve_title() -> String:
	if not speaker_title.strip_edges().is_empty():
		return speaker_title
	match prop_kind:
		"bookshelf": return "BOOKSHELF"
		"console": return "PALEO-SWITCH CONSOLE"
		"tv": return "KINDLE ISLES TV"
		"aquarium": return "PREHISTORIC AQUARIUM"
		"poster": return "FRAMED POSTER"
		"fridge": return "PANTRY FRIDGE"
		"stove_pot": return "SIMMERING POT"
		"plushies": return "STARTER PLUSHIES"
		"coat_rack": return "ENTRY COAT RACK"
		"amber_showcase": return "AMBER FOSSIL SHOWCASE"
		"microscope": return "AMBER-EXTRACTION BENCH"
		"fossil_table": return "FOSSIL-CLEANING TABLE"
		"study_desk": return "PROFESSOR'S STUDY DESK"
		"blueprints": return "WHEELWORKS BLUEPRINTS"
		"display_bike": return "PALEO-BIKE SHOWROOM"
		"spinning_gears": return "AMBER-GEAR CONTRAPTION"
		"chalkboard": return "TACTICAL CHALKBOARD"
		"training_dummy": return "SPARRING DUMMY RACK"
		"apex_banners": return "APEX HONOR WALL"
		"tea_kettle": return "BERRY-TEA STATION"
		"mart_orbs": return "POKÉBALL DISPLAY"
		"mart_medicine": return "MEDICINE & BERRIES"
		"mart_gear": return "FIELD GEAR CORNER"
		_: return "INSPECT"


func interact(player: OverworldPlayer = null) -> void:
	if prop_kind == "display_bike" and get_parent() != null:
		var cog := get_parent().get_node_or_null("BasaltWheelworksMasterCog") as WheelwrightNPC
		if is_instance_valid(cog) and cog.get_quest_phase() == "pitch_1m_gag":
			cog.trigger_heist_from_display_bike(player)
			return
	var line := resolve_next_line()
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.02, -4.0)
	_show_flavor_banner(_resolve_title(), line)
	prop_inspected.emit(prop_kind, line)


func _show_flavor_banner(title_txt: String, body_txt: String) -> void:
	if not is_inside_tree():
		return
	if is_instance_valid(_banner_layer):
		_banner_layer.queue_free()
	_banner_layer = CanvasLayer.new()
	_banner_layer.layer = 78
	add_child(_banner_layer)

	var panel := PanelContainer.new()
	panel.position = Vector2(16.0, 174.0)
	panel.size = Vector2(352.0, 56.0)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.08, 0.14, 0.96)
	sb.border_color = accent_color
	sb.anti_aliasing = false
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(5)
	panel.add_theme_stylebox_override("panel", sb)
	_banner_layer.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	panel.add_child(vb)

	var t_font: Font = pixel_font if pixel_font != null else ZoneBannerRibbon.get_title_font()
	var b_font: Font = pixel_font if pixel_font != null else ZoneBannerRibbon.get_subtitle_font()

	var t_lbl := Label.new()
	t_lbl.text = title_txt
	t_lbl.add_theme_font_size_override("font_size", 10)
	t_lbl.add_theme_color_override("font_color", accent_color)
	if t_font != null:
		t_lbl.add_theme_font_override("font", t_font)
	vb.add_child(t_lbl)

	var b_lbl := Label.new()
	b_lbl.text = body_txt
	b_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b_lbl.add_theme_font_size_override("font_size", 10)
	b_lbl.add_theme_color_override("font_color", Color(0.96, 0.96, 0.92))
	if b_font != null:
		b_lbl.add_theme_font_override("font", b_font)
	vb.add_child(b_lbl)

	var tw := create_tween()
	tw.tween_interval(3.0)
	tw.tween_property(panel, "modulate:a", 0.0, 0.25)
	tw.tween_callback(func() -> void:
		if is_instance_valid(_banner_layer):
			_banner_layer.queue_free()
	)


func _draw() -> void:
	if not draw_2d_prop:
		return
	var hw := collider_size.x * 0.5
	var hh := collider_size.y * 0.5
	if prop_kind == "bookshelf":
		draw_rect(Rect2(-hw, -hh - 6.0, collider_size.x, collider_size.y + 6.0), Color(0.24, 0.14, 0.08), true)
		draw_rect(Rect2(-hw + 2.0, -hh - 4.0, collider_size.x - 4.0, 5.0), Color(0.72, 0.28, 0.24), true)
		draw_rect(Rect2(-hw + 2.0, -hh + 3.0, collider_size.x - 4.0, 5.0), Color(0.24, 0.58, 0.72), true)
