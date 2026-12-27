class_name HoneyTree
extends StaticBody2D

## Gen 4-Style Golden-Barked Amber-Honey Tree for Mesozoic Botany & Rare Hunting.
## 3 visual states tracked in GameState.honey_trees[tree_id]:
##   0: DRY       - Tall prehistoric conifer with warm golden-amber bark.
##   1: SLATHERED - Glistening dripping amber-sap coat on trunk + warm amber sap drips.
##   2: ATTRACTED - Rhythmic sway every 1.2s + leaf rustle particles/SFX + nearby '!' cue.
## Stays ATTRACTED until checked so rare spawns (including Gildodon!) are never lost.

signal honey_state_changed(tree_id: String, new_state: int)
signal honey_slathered(tree_id: String, bait_id: String)
signal honey_tree_swayed(tree_id: String)
signal honey_encounter_triggered(tree_id: String, species_id: String, tier: String)

const BATTLE_SCENE_PATH: String = "res://scenes/arena_battle.tscn"
static var _tex_cache: Dictionary = {}

@export var tree_id: String = ""
@export var zone_id: String = "route_1"
@export var auto_save_on_interact: bool = true
@export var launch_battle_on_encounter: bool = true
@export var pixel_font: Font

var _col: CollisionShape2D = null
var _sprite: Sprite2D = null
var _ui_layer: CanvasLayer = null
var _banner_layer: CanvasLayer = null
var _active_player: OverworldPlayer = null

var _state: int = 0
var _bait_id: String = ""
var _anim_t: float = 0.0
var _sway_cd: float = 1.2
var _sway_burst_t: float = 0.0
var _last_encounter_context: Dictionary = {}


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	collision_layer = 2
	collision_mask = 0
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not is_in_group("honey_trees"):
		add_to_group("honey_trees")

	if tree_id.strip_edges().is_empty():
		var p_nm: String = str(get_parent().name) if get_parent() != null else "zone"
		tree_id = ("honey_%s_%s" % [p_nm, str(name)]).to_lower()
	else:
		tree_id = tree_id.strip_edges().to_lower()

	_ensure_structure()
	if GameState != null:
		GameState.ensure_honey_tree(tree_id, zone_id)
		if not GameState.honey_tree_changed.is_connected(_on_gs_honey_tree_changed):
			GameState.honey_tree_changed.connect(_on_gs_honey_tree_changed)
	refresh_honey_state()


func _exit_tree() -> void:
	if GameState != null and GameState.honey_tree_changed.is_connected(_on_gs_honey_tree_changed):
		GameState.honey_tree_changed.disconnect(_on_gs_honey_tree_changed)
	_close_modal(true)


func _ensure_structure() -> void:
	_col = get_node_or_null("CollisionShape2D") as CollisionShape2D
	if _col == null:
		_col = CollisionShape2D.new()
		_col.name = "CollisionShape2D"
		var rect := RectangleShape2D.new()
		rect.size = Vector2(18.0, 12.0)
		_col.shape = rect
		_col.position = Vector2(0.0, 4.0)
		add_child(_col)

	_sprite = get_node_or_null("HoneyTreeSprite") as Sprite2D
	if _sprite == null:
		_sprite = Sprite2D.new()
		_sprite.name = "HoneyTreeSprite"
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_sprite.centered = true
		_sprite.offset = Vector2(0.0, -16.0)
		add_child(_sprite)


func get_honey_state() -> int:
	if GameState == null:
		return _state
	var ht := GameState.ensure_honey_tree(tree_id, zone_id)
	return int(ht.get("state", GameState.HoneyTreeState.DRY))


func get_active_bait_id() -> String:
	if GameState == null:
		return _bait_id
	var ht := GameState.ensure_honey_tree(tree_id, zone_id)
	return str(ht.get("bait_id", "")).strip_edges().to_lower()


func is_spiced_bait_active() -> bool:
	return get_active_bait_id() == "spiced_honey_bait"


func refresh_honey_state() -> void:
	var prev := _state
	_state = get_honey_state()
	_bait_id = get_active_bait_id()
	if is_instance_valid(_sprite):
		_sprite.texture = resolve_honey_tree_texture(_state, is_spiced_bait_active())
	if prev != _state:
		honey_state_changed.emit(tree_id, _state)
	queue_redraw()


func _on_gs_honey_tree_changed(changed_tid: String, _new_state: int) -> void:
	if changed_tid.strip_edges().to_lower() == tree_id:
		refresh_honey_state()


func get_current_texture() -> Texture2D:
	return resolve_honey_tree_texture(_state, is_spiced_bait_active())


static func resolve_honey_tree_texture(state: int, is_spiced: bool = false) -> Texture2D:
	var key := "honey_%d_%d" % [state, 1 if is_spiced else 0]
	if _tex_cache.has(key):
		return _tex_cache[key] as Texture2D

	# Prefer unified Cycad/Araucaria-benchmark HD-2D pixel-art Honey Tree sprites on disk!
	var disk_path := "res://assets/props/honey_trees/honey_tree_dry.png"
	if state >= GameState.HoneyTreeState.SLATHERED:
		disk_path = "res://assets/props/honey_trees/honey_tree_spiced.png" if is_spiced else "res://assets/props/honey_trees/honey_tree_slathered.png"
	if ResourceLoader.exists(disk_path):
		var loaded := ResourceLoader.load(disk_path) as Texture2D
		if loaded != null:
			_tex_cache[key] = loaded
			return loaded

	# Fallback procedural 40x52 TEXTURE_FILTER_NEAREST golden-barked prehistoric conifer sprite
	var img := Image.create(40, 52, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var ink := Color(0.10, 0.07, 0.05, 1.0)
	var bark_dk := Color(0.46, 0.28, 0.09, 1.0)
	var bark := Color(0.72, 0.48, 0.16, 1.0)
	var bark_hi := Color(0.94, 0.72, 0.28, 1.0)
	var pine_dk := Color(0.14, 0.34, 0.16, 1.0)
	var pine := Color(0.24, 0.52, 0.22, 1.0)
	var pine_hi := Color(0.44, 0.70, 0.28, 1.0)
	var gold_needle := Color(0.84, 0.68, 0.22, 1.0)
	var honey_col := Color(1.00, 0.52, 0.16, 1.0) if is_spiced else Color(1.00, 0.78, 0.18, 1.0)
	var honey_hi := Color(1.00, 0.86, 0.44, 1.0) if is_spiced else Color(1.00, 0.96, 0.62, 1.0)

	# Flared golden-amber roots & thick stately conifer trunk
	for y in range(28, 50):
		var half_w: int = 4 + (2 if y >= 45 else (1 if y >= 41 else 0))
		for x in range(20 - half_w, 20 + half_w):
			if x == 20 - half_w or x == 20 + half_w - 1 or y == 49:
				img.set_pixel(x, y, ink)
			elif x <= 18:
				img.set_pixel(x, y, bark_dk)
			elif x >= 21:
				img.set_pixel(x, y, bark_hi)
			else:
				img.set_pixel(x, y, bark)
	# Warm golden amber bark ridges
	for ry in [32, 36, 40, 44]:
		img.set_pixel(19, ry, bark_hi)
		img.set_pixel(20, ry + 1, bark_dk)

	# 3-tiered prehistoric conifer canopy with warm golden-tipped needles!
	var tiers: Array[Array] = [
		[19, 32, 16], # Lower tier (top_y, bot_y, max_half_w)
		[10, 23, 13], # Mid tier
		[2,  14,  9], # Crown spire
	]
	for t in tiers:
		var y0: int = int(t[0])
		var y1: int = int(t[1])
		var mw: int = int(t[2])
		for y in range(y0, y1 + 1):
			var frac := float(y - y0) / maxf(1.0, float(y1 - y0))
			var hw := maxi(1, int(round(frac * float(mw))))
			for x in range(20 - hw, 20 + hw + 1):
				if x < 1 or x > 38:
					continue
				var edge := (x == 20 - hw or x == 20 + hw or y == y1)
				if edge:
					img.set_pixel(x, y, ink)
				elif y <= y0 + 2 or ((x + y) % 7 == 0 and frac < 0.65):
					img.set_pixel(x, y, gold_needle)
				elif frac < 0.45:
					img.set_pixel(x, y, pine_hi)
				elif frac < 0.80:
					img.set_pixel(x, y, pine)
				else:
					img.set_pixel(x, y, pine_dk)

	# State 1 (SLATHERED) & State 2 (ATTRACTED): glistening dripping amber-sap coat on trunk!
	if state >= GameState.HoneyTreeState.SLATHERED:
		for y in range(33, 44):
			for x in range(17, 23):
				var drip_len := 43 if (x == 18 or x == 21) else (41 if x == 20 else 39)
				if y <= drip_len:
					img.set_pixel(x, y, honey_hi if (x == 21 or y == 34) else honey_col)
		# Glossy hanging sap droplets
		img.set_pixel(18, 44, honey_hi)
		img.set_pixel(18, 45, honey_col)
		img.set_pixel(21, 44, honey_hi)
		img.set_pixel(21, 45, honey_col)
		img.set_pixel(21, 46, honey_col)

	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func clear_cache() -> void:
	_tex_cache.clear()


func _process(delta: float) -> void:
	_anim_t += delta
	if _state == GameState.HoneyTreeState.ATTRACTED:
		_sway_cd -= delta
		if _sway_cd <= 0.0:
			_sway_cd = 1.2
			_sway_burst_t = 0.42
			_spawn_2d_leaf_rustle()
			honey_tree_swayed.emit(tree_id)
			if AudioManager != null and _is_player_nearby(145.0):
				AudioManager.play_world_sfx("honey_shake", "grass", -4.0)

	if _sway_burst_t > 0.0:
		_sway_burst_t = maxf(0.0, _sway_burst_t - delta)
		if is_instance_valid(_sprite):
			var dec := _sway_burst_t / 0.42
			_sprite.position.x = sin(_anim_t * 48.0) * 2.4 * dec
			_sprite.rotation = sin(_anim_t * 44.0) * 0.08 * dec
	elif is_instance_valid(_sprite):
		_sprite.position.x = 0.0
		_sprite.rotation = sin(_anim_t * 1.6) * 0.015


func _is_player_nearby(max_px: float) -> bool:
	if not is_inside_tree() or get_tree() == null:
		return false
	for p in get_tree().get_nodes_in_group("player"):
		if p is Node2D and is_instance_valid(p):
			if (p as Node2D).global_position.distance_to(global_position) <= max_px:
				return true
	return false


# ==============================================================================
# [E] Interaction: Slather Honey -> Wait -> Trigger Exclusive Honey Encounter!
# ==============================================================================

func interact(player: OverworldPlayer = null) -> void:
	refresh_honey_state()
	_active_player = player
	match _state:
		GameState.HoneyTreeState.DRY:
			_open_slather_modal(player)
		GameState.HoneyTreeState.SLATHERED:
			var rem: int = GameState.get_honey_tree_battles_remaining(tree_id) if GameState != null else 4
			var bait_nm := "Spiced Honey Bait" if is_spiced_bait_active() else "Sweet Amber-Honey"
			if AudioManager != null:
				AudioManager.play_ui_sfx("cursor")
			_show_banner("Glistening %s coats the golden bark! Check back after %d more battle(s) or a rest in bed." % [bait_nm, maxi(1, rem)], Color(0.98, 0.74, 0.22))
		GameState.HoneyTreeState.ATTRACTED:
			trigger_attracted_encounter(player)


func slather_direct(bait_item_id: String = "sweet_amber_honey") -> Dictionary:
	## Slathers Sweet Amber-Honey or Spiced Honey Bait onto Dry golden bark.
	var res := GameState.slather_honey_tree(tree_id, bait_item_id, zone_id, auto_save_on_interact)
	if bool(res.get("ok", false)):
		refresh_honey_state()
		if AudioManager != null:
			AudioManager.play_world_sfx("honey_slather")
		honey_slathered.emit(tree_id, bait_item_id)
		var label := "Spiced Honey Bait (2x Rare/Ultra-Rare odds!)" if bait_item_id == "spiced_honey_bait" else "Sweet Amber-Honey"
		_show_banner("Slathered %s onto the golden bark! Check back after 4 battles or resting in bed." % label, Color(1.0, 0.76, 0.20))
	return res


static func _has_usable_party_pokemon() -> bool:
	if GameState == null or GameState.party.is_empty():
		return false
	for mon in GameState.party:
		if mon is Dictionary and not bool((mon as Dictionary).get("is_egg", false)) and int((mon as Dictionary).get("hp", 0)) > 0:
			return true
	return false


func trigger_attracted_encounter(player: OverworldPlayer = null, forced_roll: float = -1.0) -> Dictionary:
	## Triggers the Honey-Tree-Exclusive wild PB Ranked encounter & resets tree to Dry Bark!
	refresh_honey_state()
	if _state != GameState.HoneyTreeState.ATTRACTED:
		return { "ok": false, "reason": "not_attracted" }
	if not _has_usable_party_pokemon():
		if AudioManager != null:
			AudioManager.play_ui_sfx("cancel")
		_show_banner("Something wild is rustling in the Amber-Honey Tree—get a partner Pokémon from Prof. Von Valencius's Lab before shaking it!", Color(0.96, 0.54, 0.24))
		var act_p0 := player if is_instance_valid(player) else _active_player
		if is_instance_valid(act_p0):
			act_p0.set_movement_locked(false)
		return { "ok": false, "reason": "no_pokemon" }
	var used_spiced := is_spiced_bait_active()
	var roll := TreeEncounterTables.roll_honey_tree_encounter(zone_id, used_spiced, -1, forced_roll)
	var sp_id := str(roll.get("species_id", "amberglow"))
	var tier := str(roll.get("tier", "common"))
	var enc: Dictionary = roll.get("encounter", {}) as Dictionary
	var sp_name := str(enc.get("display_name", sp_id.capitalize()))

	if AudioManager != null:
		AudioManager.play_world_sfx("exclamation_alert")
		AudioManager.play_cry(sp_id, 1.0)

	var ctx := {
		"mode": "wild",
		"is_honey_tree_encounter": true,
		"honey_tree_id": tree_id,
		"honey_tier": tier,
		"used_spiced_bait": used_spiced,
		"zone_id": zone_id,
		"habitat_id": GameState.current_habitat_id if GameState != null else "cycad_trail",
		"encounter": enc,
		"is_boss": false,
	}
	_last_encounter_context = ctx
	honey_encounter_triggered.emit(tree_id, sp_id, tier)

	var rarity_tag := "ULTRA-RARE " if tier == "ultra_rare" else ("RARE " if tier == "rare" else "")
	var shiny_tag := "★ SHINY " if bool(enc.get("is_shiny", false)) else ""
	_show_banner("(!) A %s%swild %s leaped out from the Amber-Honey Tree!" % [shiny_tag, rarity_tag, sp_name], Color(1.0, 0.68, 0.18))

	if launch_battle_on_encounter and is_inside_tree() and GameState != null:
		var act_p := player if is_instance_valid(player) else _active_player
		if is_instance_valid(act_p):
			act_p.set_movement_locked(true)
		var cur_scene := get_tree().current_scene.scene_file_path if get_tree().current_scene != null else "res://scenes/overworld/route_1.tscn"
		var ret_pos := act_p.global_position if is_instance_valid(act_p) else global_position + Vector2(0.0, 20.0)
		var ret_dir := act_p.facing_dir if is_instance_valid(act_p) else Vector2.DOWN
		GameState.snapshot_overworld_return_state(cur_scene, ret_pos, ret_dir)
		GameState.pending_battle_context = ctx
		var h_tw := create_tween()
		h_tw.tween_interval(0.65)
		h_tw.tween_callback(func() -> void:
			if is_instance_valid(act_p):
				act_p.set_movement_locked(false)
			GameState.transition_to_scene(BATTLE_SCENE_PATH, "", 0.24)
		)
	return { "ok": true, "species_id": sp_id, "tier": tier, "context": ctx }


func get_last_encounter_context() -> Dictionary:
	return _last_encounter_context


func _open_slather_modal(player: OverworldPlayer) -> void:
	var honey_qty: int = int(GameState.bag.get("sweet_amber_honey", 0)) if GameState != null else 0
	var spiced_qty: int = int(GameState.bag.get("spiced_honey_bait", 0)) if GameState != null else 0
	if honey_qty <= 0 and spiced_qty <= 0:
		if AudioManager != null:
			AudioManager.play_ui_sfx("cursor")
		_show_banner("Warm golden-amber bark! Bring Sweet Amber-Honey or Spiced Honey Bait from the Berry Stall to slather here.", Color(0.96, 0.72, 0.22))
		return

	if is_instance_valid(player):
		player.set_movement_locked(true)
	_close_modal(false)
	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "HoneyTreeModalLayer"
	_ui_layer.layer = 82
	add_child(_ui_layer)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if ResourceLoader.exists("res://ui/amber_hd2d_theme.tres"):
		root.theme = load("res://ui/amber_hd2d_theme.tres") as Theme
	_ui_layer.add_child(root)

	var panel := PanelContainer.new()
	panel.position = Vector2(34.0, 114.0)
	panel.size = Vector2(316.0, 110.0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.06, 0.10, 0.94)
	sb.border_color = Color(0.98, 0.72, 0.18)
	sb.anti_aliasing = false
	sb.set_border_width_all(1)
	sb.border_width_left = 3
	sb.set_corner_radius_all(3)
	sb.set_content_margin_all(7)
	panel.add_theme_stylebox_override("panel", sb)
	root.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	panel.add_child(vb)

	var hdr := Label.new()
	hdr.text = "AMBER-HONEY TREE — GOLDEN BARK"
	hdr.add_theme_font_size_override("font_size", 7)
	hdr.add_theme_color_override("font_color", Color(1.0, 0.80, 0.28))
	vb.add_child(hdr)

	var body := Label.new()
	body.text = "The fragrant conifer bark catches warm amber resin. Slather honey to lure Honey-Tree-exclusive Mesozoic species — scouts whisper of rare shimmering visitors!"
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 7)
	body.add_theme_color_override("font_color", Color(0.96, 0.94, 0.88))
	vb.add_child(body)

	var btns: Array[Button] = []
	if spiced_qty > 0:
		var b_sp := _make_btn("SLATHER SPICED HONEY BAIT (x%d) [2x RARE & GILDODON!]" % spiced_qty, Color(1.0, 0.48, 0.16))
		b_sp.pressed.connect(func() -> void:
			_close_modal(true)
			slather_direct("spiced_honey_bait")
		)
		vb.add_child(b_sp)
		btns.append(b_sp)
	if honey_qty > 0:
		var b_hn := _make_btn("SLATHER SWEET AMBER-HONEY (x%d)" % honey_qty, Color(0.98, 0.74, 0.20))
		b_hn.pressed.connect(func() -> void:
			_close_modal(true)
			slather_direct("sweet_amber_honey")
		)
		vb.add_child(b_hn)
		btns.append(b_hn)
	var b_no := _make_btn("LEAVE IT", Color(0.54, 0.62, 0.72))
	b_no.pressed.connect(func() -> void:
		if AudioManager != null:
			AudioManager.play_ui_sfx("cancel")
		_close_modal(true)
	)
	vb.add_child(b_no)
	btns.append(b_no)
	if not btns.is_empty():
		btns[0].call_deferred("grab_focus")


func _make_btn(txt: String, col: Color) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(0.0, 18.0)
	b.add_theme_font_size_override("font_size", 7)
	var sn := StyleBoxFlat.new()
	sn.bg_color = Color(0.10, 0.13, 0.19, 0.94)
	sn.border_color = col.darkened(0.18)
	sn.set_border_width_all(1)
	sn.set_corner_radius_all(2)
	sn.set_content_margin_all(3)
	sn.anti_aliasing = false
	var sf := sn.duplicate() as StyleBoxFlat
	sf.bg_color = Color(0.17, 0.21, 0.29, 0.98)
	sf.border_color = Color(1.0, 0.82, 0.32)
	sf.set_border_width_all(2)
	b.add_theme_stylebox_override("normal", sn)
	b.add_theme_stylebox_override("hover", sf)
	b.add_theme_stylebox_override("focus", sf)
	b.add_theme_stylebox_override("pressed", sf)
	b.add_theme_color_override("font_color", Color(0.97, 0.96, 0.90))
	return b


func _close_modal(unlock_player: bool) -> void:
	if is_instance_valid(_ui_layer):
		_ui_layer.queue_free()
		_ui_layer = null
	if unlock_player and is_instance_valid(_active_player):
		_active_player.set_movement_locked(false)


func _spawn_2d_leaf_rustle() -> void:
	if not is_inside_tree():
		return
	var p := CPUParticles2D.new()
	p.position = Vector2(0.0, -18.0)
	p.one_shot = true
	p.explosiveness = 0.80
	p.amount = 8
	p.lifetime = 0.50
	p.direction = Vector2(0.0, -1.0)
	p.spread = 100.0
	p.gravity = Vector2(0.0, 85.0)
	p.initial_velocity_min = 18.0
	p.initial_velocity_max = 42.0
	p.scale_amount_min = 2.0
	p.scale_amount_max = 3.5
	p.color = Color(0.96, 0.78, 0.24)
	add_child(p)
	p.emitting = true
	get_tree().create_timer(0.65).timeout.connect(p.queue_free, CONNECT_ONE_SHOT)


func _show_banner(text: String, accent: Color) -> void:
	if not is_inside_tree():
		return
	if is_instance_valid(_banner_layer):
		_banner_layer.queue_free()
	_banner_layer = CanvasLayer.new()
	_banner_layer.layer = 79
	add_child(_banner_layer)

	var panel := PanelContainer.new()
	panel.position = Vector2(22.0, 178.0)
	panel.size = Vector2(340.0, 48.0)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.06, 0.10, 0.94)
	sb.border_color = accent
	sb.anti_aliasing = false
	sb.set_border_width_all(1)
	sb.border_width_left = 3
	sb.set_corner_radius_all(3)
	sb.set_content_margin_all(6)
	panel.add_theme_stylebox_override("panel", sb)
	_banner_layer.add_child(panel)

	var lbl := Label.new()
	lbl.text = text
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", 7)
	lbl.add_theme_color_override("font_color", Color(0.97, 0.96, 0.90))
	panel.add_child(lbl)

	var banner_ref := _banner_layer
	var close_banner := func() -> void:
		if is_instance_valid(banner_ref):
			banner_ref.queue_free()
		if _banner_layer == banner_ref:
			_banner_layer = null
	var tw := create_tween()
	tw.tween_interval(3.0)
	tw.tween_property(panel, "modulate:a", 0.0, 0.24)
	tw.tween_callback(close_banner)
	HD2DDialogueBox.attach_dismiss_on_confirm(banner_ref, tw, close_banner)
