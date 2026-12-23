class_name BerryStallNPC
extends StaticBody2D

## Outdoor Handcrafted Berry & Sap Market Stall run by the Botanist / Berry Master.
##  - First-Talk Starter Kit: Amber-Gourd Pail (StoryFlags.HAS_WATERING_PAIL = true),
##    2 Oran-Sap Berries, and 1 Sweet Amber-Honey jar!
##  - Tabbed amber_hd2d_theme.tres Shop UI:
##      * BUY: Always-in-stock berries, Rich Volcanic Mulch, Sweet Amber-Honey,
##             Apex Trial unlocks (Trial 2/4/6), and Rotating Discounted "Rare Pick"!
##      * SELL / TRADE: Sell surplus berries & Fossilized Sap Chunks (1,200 Cr),
##             trade 5 common berries -> 1 Mulch or Honey, or trade 1 Sap Chunk -> any rare berry!
##      * BLEND (Amber-Sap Blending): Combine 3 Berries + 1 Sweet Amber-Honey into
##             Amber-Nectar (100% HP + all status cure) or Spiced Honey Bait (2x Rare/Ultra-Rare Honey pulls)!

signal starter_kit_awarded(npc_name: String)
signal stall_transaction_completed(kind: String, item_id: String, quantity: int)
signal stall_closed

const ALWAYS_STOCK_IDS: Array[String] = [
	"oran_sap_berry",
	"cinder_pecha_berry",
	"frost_cheri_berry",
	"rich_volcanic_mulch",
	"sweet_amber_honey",
]

const PROGRESSION_UNLOCKS: Array[Dictionary] = [
	{ "item_id": "amber_sitrus_berry", "min_trials": 2 },
	{ "item_id": "lum_amber_berry",    "min_trials": 4 },
	{ "item_id": "swift_salac_berry",  "min_trials": 6 },
]

const COMMON_TRADE_BERRIES: Array[String] = [
	"oran_sap_berry",
	"cinder_pecha_berry",
	"frost_cheri_berry",
]

const RARE_TRADE_BERRIES: Array[String] = [
	"amber_sitrus_berry",
	"lum_amber_berry",
	"swift_salac_berry",
]

const RARE_PICK_DISCOUNT: float = 0.70

@export var npc_id: String = "basalt_botanist"
@export var dialogue_id: String = "basalt_botanist"
@export var stall_id: String = "basalt_berry_stall"
@export var botanist_name: String = "Botanist Tala"
@export var stall_title: String = "AMBER BERRY & SAP STALL"
@export var facing_dir: Vector2 = Vector2.DOWN
@export var draw_2d_stall: bool = true
@export var pixel_font: Font

var _ui_layer: CanvasLayer = null
var _banner_layer: CanvasLayer = null
var _active_player: OverworldPlayer = null
var _active_tab: int = 0 # 0=BUY, 1=SELL/TRADE, 2=BLEND
var _list_box: VBoxContainer = null
var _wallet_lbl: Label = null
var _feedback_lbl: Label = null
var _tab_btns: Array[Button] = []
var _qty_modal: ShopQuantityModal = null


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	collision_layer = 2
	collision_mask = 0
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not is_in_group("berry_stalls"):
		add_to_group("berry_stalls")

	if get_node_or_null("CollisionShape2D") == null:
		var col := CollisionShape2D.new()
		col.name = "CollisionShape2D"
		var rect := RectangleShape2D.new()
		rect.size = Vector2(42.0, 26.0)
		col.shape = rect
		add_child(col)
	queue_redraw()


func _exit_tree() -> void:
	close_stall_ui(true)


func should_show_gift_cue() -> bool:
	return GameState != null and not GameState.has_amber_gourd_pail()


func get_effective_dialogue_id() -> String:
	var did := dialogue_id.strip_edges().to_lower()
	return did if not did.is_empty() else npc_id.strip_edges().to_lower()


func _draw() -> void:
	if not draw_2d_stall:
		return
	# Handcrafted pixel-art 2D fallback wooden Berry & Sap Market Stall (for 2D zones like Sparkcrag City!)
	var ink := Color(0.10, 0.07, 0.05)
	var wood_dk := Color(0.38, 0.24, 0.14)
	var wood := Color(0.58, 0.39, 0.22)
	var wood_hi := Color(0.74, 0.53, 0.31)
	var awn_a := Color(0.86, 0.42, 0.16)
	var awn_b := Color(0.95, 0.88, 0.72)

	# Shadow & wooden counter base
	draw_rect(Rect2(-20, 6, 40, 8), Color(0, 0, 0, 0.32), true)
	draw_rect(Rect2(-19, -4, 38, 14), ink, true)
	draw_rect(Rect2(-18, -3, 36, 12), wood, true)
	draw_rect(Rect2(-18, -3, 36, 3), wood_hi, true)
	draw_rect(Rect2(-18, 6, 36, 3), wood_dk, true)

	# Woven pixel berry baskets + glowing amber honey jars on counter
	draw_rect(Rect2(-15, -6, 8, 5), Color(0.68, 0.48, 0.24), true)
	draw_rect(Rect2(-14, -7, 6, 3), Color(0.24, 0.64, 0.98), true) # Oran-Sap basket
	draw_rect(Rect2(-5, -6, 8, 5), Color(0.68, 0.48, 0.24), true)
	draw_rect(Rect2(-4, -7, 6, 3), Color(0.96, 0.42, 0.62), true) # Cinder-Pecha basket
	draw_rect(Rect2(6, -7, 5, 6), Color(1.0, 0.78, 0.18), true) # Amber-Honey jar
	draw_rect(Rect2(12, -6, 4, 5), Color(1.0, 0.54, 0.16), true) # Spiced jar

	# Corner posts & striped canvas awning
	draw_rect(Rect2(-18, -24, 3, 21), wood_dk, true)
	draw_rect(Rect2(15, -24, 3, 21), wood_dk, true)
	draw_rect(Rect2(-21, -28, 42, 11), ink, true)
	for i in range(6):
		draw_rect(Rect2(-20 + i * 6.66, -27, 6.66, 9), awn_a if i % 2 == 0 else awn_b, true)
	# Warm hanging lantern on right post
	draw_rect(Rect2(16, -15, 4, 5), Color(1.0, 0.86, 0.34), true)


# ==============================================================================
# Interaction & First-Talk Starter Kit
# ==============================================================================

func interact(player: OverworldPlayer = null) -> void:
	if GameState == null:
		return
	_active_player = player
	if not GameState.has_amber_gourd_pail():
		claim_starter_kit()
		return
	open_stall_ui(player)


func claim_starter_kit(auto_save: bool = false) -> Dictionary:
	## First-Talk Starter Kit: Amber-Gourd Pail (HAS_WATERING_PAIL = true), 2 Oran-Sap Berries, 1 Sweet Amber-Honey!
	if GameState == null:
		return { "ok": false }
	var first_time := GameState.grant_amber_gourd_pail(false)
	if first_time:
		GameState.bag["oran_sap_berry"] = int(GameState.bag.get("oran_sap_berry", 0)) + 2
		GameState.bag["sweet_amber_honey"] = int(GameState.bag.get("sweet_amber_honey", 0)) + 1
		if auto_save:
			GameState.save_game()
		if AudioManager != null:
			AudioManager.play_jingle("item_get")
		starter_kit_awarded.emit(botanist_name)
		_show_banner(
			botanist_name.to_upper(),
			"Welcome to my Berry & Sap Stall! Take this Amber-Gourd Pail, 2 Oran-Sap Berries & 1 Sweet Amber-Honey! Plant berries in soft soil, water them, and slather golden Amber-Honey Trees out on the routes! Talk to me anytime to shop or blend sap!"
		)
	return { "ok": true, "first_time": first_time }


# ==============================================================================
# Authoritative Catalog, Buy/Sell/Trade & Amber-Sap Blending API
# ==============================================================================

func get_buy_catalog() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var cleared_n: int = GameState.get_cleared_trials_count() if GameState != null else 0

	# 1. Always in stock
	for iid in ALWAYS_STOCK_IDS:
		var meta := _get_item_meta(iid)
		out.append({
			"item_id": iid,
			"display_name": str(meta.get("display_name", iid)),
			"price": int(meta.get("price", 300)),
			"desc": str(meta.get("desc", "")),
			"accent": meta.get("accent", Color(0.96, 0.78, 0.30)) as Color,
			"tag": "IN STOCK",
			"unlocked": true,
		})

	# 2. Progression unlocks tied to cleared Apex Trials
	for entry in PROGRESSION_UNLOCKS:
		var iid := str(entry["item_id"])
		var req_t := int(entry["min_trials"])
		var meta := _get_item_meta(iid)
		var unlocked := cleared_n >= req_t
		out.append({
			"item_id": iid,
			"display_name": str(meta.get("display_name", iid)),
			"price": int(meta.get("price", 1000)),
			"desc": str(meta.get("desc", "")) if unlocked else ("Unlocks after clearing Apex Trial %d." % req_t),
			"accent": meta.get("accent", Color(0.98, 0.78, 0.24)) as Color,
			"tag": "TRIAL %d" % req_t,
			"unlocked": unlocked,
		})

	# 3. Rotating Discounted "Rare Pick" Slot (refreshes every 5 battles or rest!)
	if GameState != null:
		var pick_id := GameState.get_stall_rare_pick_berry_id()
		var pmeta := _get_item_meta(pick_id)
		var base_p := int(pmeta.get("price", 1000))
		var sale_p := maxi(100, int(round(float(base_p) * RARE_PICK_DISCOUNT)))
		out.append({
			"item_id": pick_id,
			"display_name": "★ RARE PICK: %s" % str(pmeta.get("display_name", pick_id)),
			"price": sale_p,
			"desc": "Rotating 30%% OFF rare battle berry! Refreshes every 5 battles or after resting.",
			"accent": Color(1.0, 0.82, 0.26),
			"tag": "30% OFF",
			"unlocked": true,
			"is_rare_pick": true,
		})
	return out


func buy_item(item_id: String, quantity: int = 1, price_override: int = -1, auto_save: bool = false) -> Dictionary:
	if GameState == null or quantity <= 0:
		return { "ok": false, "reason": "invalid" }
	var iid := item_id.strip_edges().to_lower()
	var unit_price: int = price_override if price_override > 0 else int(_get_item_meta(iid).get("price", 0))
	if unit_price <= 0:
		return { "ok": false, "reason": "unknown_item" }
	var total := unit_price * quantity
	if GameState.wallet < total:
		return { "ok": false, "reason": "insufficient_funds", "cost": total }
	GameState.wallet = maxi(0, GameState.wallet - total)
	GameState.wallet_changed.emit(GameState.wallet)
	GameState.bag[iid] = int(GameState.bag.get(iid, 0)) + quantity
	if auto_save:
		GameState.save_game()
	if AudioManager != null:
		AudioManager.play_sfx("item_pickup", 0.02, -2.0, "SFX_UI")
	stall_transaction_completed.emit("buy", iid, quantity)
	return { "ok": true, "item_id": iid, "quantity": quantity, "cost": total }


func sell_item(item_id: String, quantity: int = 1, auto_save: bool = false) -> Dictionary:
	if GameState == null or quantity <= 0:
		return { "ok": false, "reason": "invalid" }
	var iid := item_id.strip_edges().to_lower()
	var owned: int = int(GameState.bag.get(iid, 0))
	if owned < quantity:
		return { "ok": false, "reason": "not_enough" }
	var sell_unit: int = _get_sell_price(iid)
	if sell_unit <= 0:
		return { "ok": false, "reason": "unsellable" }
	GameState.bag[iid] = owned - quantity
	if int(GameState.bag[iid]) <= 0:
		GameState.bag.erase(iid)
	var earned := sell_unit * quantity
	GameState.wallet += earned
	GameState.wallet_changed.emit(GameState.wallet)
	if auto_save:
		GameState.save_game()
	if AudioManager != null:
		AudioManager.play_ui_sfx("confirm")
	stall_transaction_completed.emit("sell", iid, quantity)
	return { "ok": true, "item_id": iid, "quantity": quantity, "earned": earned }


func trade_common_berries_for_supply(reward_item_id: String, auto_save: bool = false) -> Dictionary:
	## Trades 5 common berries (Oran-Sap / Cinder-Pecha / Frost-Cheri) for 1 Rich Volcanic Mulch or 1 Sweet Amber-Honey!
	if GameState == null:
		return { "ok": false, "reason": "no_state" }
	var reward := reward_item_id.strip_edges().to_lower()
	if reward != "rich_volcanic_mulch" and reward != "sweet_amber_honey":
		return { "ok": false, "reason": "invalid_reward" }
	var total_common := _count_common_berries()
	if total_common < 5:
		return { "ok": false, "reason": "need_5_common_berries", "have": total_common }
	var rem := 5
	for cid in COMMON_TRADE_BERRIES:
		var have := int(GameState.bag.get(cid, 0))
		if have <= 0 or rem <= 0:
			continue
		var take := mini(have, rem)
		GameState.bag[cid] = have - take
		if int(GameState.bag[cid]) <= 0:
			GameState.bag.erase(cid)
		rem -= take
	GameState.bag[reward] = int(GameState.bag.get(reward, 0)) + 1
	if auto_save:
		GameState.save_game()
	if AudioManager != null:
		AudioManager.play_sfx("item_pickup", 0.02, -2.0, "SFX_UI")
	stall_transaction_completed.emit("trade", reward, 1)
	return { "ok": true, "reward_item_id": reward }


func trade_sap_chunk_for_rare_berry(target_berry_id: String, auto_save: bool = false) -> Dictionary:
	## Trades 1 Fossilized Sap Chunk 1-for-1 for any rare battle berry (Amber-Sitrus, Lum-Amber, Swift-Salac)!
	if GameState == null:
		return { "ok": false, "reason": "no_state" }
	var bid := target_berry_id.strip_edges().to_lower()
	if not RARE_TRADE_BERRIES.has(bid):
		return { "ok": false, "reason": "invalid_rare_berry" }
	var chunks := int(GameState.bag.get("fossilized_sap_chunk", 0))
	if chunks <= 0:
		return { "ok": false, "reason": "no_sap_chunk" }
	GameState.bag["fossilized_sap_chunk"] = chunks - 1
	if int(GameState.bag["fossilized_sap_chunk"]) <= 0:
		GameState.bag.erase("fossilized_sap_chunk")
	GameState.bag[bid] = int(GameState.bag.get(bid, 0)) + 1
	if auto_save:
		GameState.save_game()
	if AudioManager != null:
		AudioManager.play_sfx("item_pickup", 0.02, -2.0, "SFX_UI")
	stall_transaction_completed.emit("sap_trade", bid, 1)
	return { "ok": true, "berry_id": bid }


func blend_recipe(output_item_id: String, auto_save: bool = false) -> Dictionary:
	## Amber-Sap Blending: Combines 3 Berries (any owned) + 1 Sweet Amber-Honey into:
	##   - "amber_nectar": Restores 100% HP & cures all status conditions in or out of battle
	##   - "spiced_honey_bait": Doubles Rare & Ultra-Rare Honey Tree encounter odds (including Gildodon!)
	if GameState == null:
		return { "ok": false, "reason": "no_state" }
	var out_id := output_item_id.strip_edges().to_lower()
	if out_id != "amber_nectar" and out_id != "spiced_honey_bait":
		return { "ok": false, "reason": "invalid_recipe" }
	if int(GameState.bag.get("sweet_amber_honey", 0)) < 1:
		return { "ok": false, "reason": "need_sweet_amber_honey" }
	var total_berries := _count_all_berries()
	if total_berries < 3:
		return { "ok": false, "reason": "need_3_berries", "have": total_berries }

	# Consume 3 berries (preferring common berries first so rare battle berries are spared when possible!)
	var rem := 3
	var spend_order: Array[String] = ["oran_sap_berry", "cinder_pecha_berry", "frost_cheri_berry", "amber_sitrus_berry", "lum_amber_berry", "swift_salac_berry"]
	for bid in spend_order:
		var have := int(GameState.bag.get(bid, 0))
		if have <= 0 or rem <= 0:
			continue
		var take := mini(have, rem)
		GameState.bag[bid] = have - take
		if int(GameState.bag[bid]) <= 0:
			GameState.bag.erase(bid)
		rem -= take
	# Consume 1 Sweet Amber-Honey
	GameState.bag["sweet_amber_honey"] = maxi(0, int(GameState.bag.get("sweet_amber_honey", 0)) - 1)
	if int(GameState.bag.get("sweet_amber_honey", 0)) <= 0:
		GameState.bag.erase("sweet_amber_honey")

	GameState.bag[out_id] = int(GameState.bag.get(out_id, 0)) + 1
	if auto_save:
		GameState.save_game()
	if AudioManager != null:
		AudioManager.play_world_sfx("blend_chime")
	stall_transaction_completed.emit("blend", out_id, 1)
	GameState.botany_item_crafted.emit(out_id, 1)
	return { "ok": true, "output_item_id": out_id }


func _count_common_berries() -> int:
	var total := 0
	if GameState != null:
		for cid in COMMON_TRADE_BERRIES:
			total += int(GameState.bag.get(cid, 0))
	return total


func _count_all_berries() -> int:
	var total := 0
	if GameState != null:
		for raw_bid in GameState.BERRIES.keys():
			total += int(GameState.bag.get(str(raw_bid), 0))
	return total


func _get_item_meta(item_id: String) -> Dictionary:
	var k := item_id.strip_edges().to_lower()
	if GameState != null:
		if GameState.BERRIES.has(k):
			var b := (GameState.BERRIES[k] as Dictionary).duplicate()
			b["accent"] = b.get("berry_color", Color(0.96, 0.78, 0.30))
			return b
		if GameState.BOTANY_ITEMS.has(k):
			return GameState.BOTANY_ITEMS[k] as Dictionary
		if GameState.RECOVERY_ITEMS.has(k):
			var r := (GameState.RECOVERY_ITEMS[k] as Dictionary).duplicate()
			r["accent"] = Color(0.98, 0.80, 0.24)
			return r
	return { "display_name": k.replace("_", " ").capitalize(), "price": 0, "desc": "", "accent": Color.WHITE }


func _get_sell_price(item_id: String) -> int:
	var k := item_id.strip_edges().to_lower()
	if GameState != null:
		if GameState.BOTANY_ITEMS.has(k):
			return int((GameState.BOTANY_ITEMS[k] as Dictionary).get("sell_price", 0))
		if GameState.BERRIES.has(k):
			return maxi(50, int(int((GameState.BERRIES[k] as Dictionary).get("price", 200)) / 2))
	return 0


# ==============================================================================
# Tabbed amber_hd2d_theme.tres Stall UI (BUY | SELL & TRADE | BLEND)
# ==============================================================================

func open_stall_ui(player: OverworldPlayer = null) -> void:
	if not is_inside_tree():
		return
	if is_instance_valid(player):
		_active_player = player
		player.set_movement_locked(true)
	close_stall_ui(false)

	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "BerryStallUILayer"
	_ui_layer.layer = 84
	add_child(_ui_layer)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if ResourceLoader.exists("res://ui/amber_hd2d_theme.tres"):
		root.theme = load("res://ui/amber_hd2d_theme.tres") as Theme
	_ui_layer.add_child(root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.01, 0.02, 0.04, 0.52)
	root.add_child(dim)

	var panel := PanelContainer.new()
	panel.position = Vector2(18.0, 14.0)
	panel.size = Vector2(348.0, 212.0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.06, 0.10, 0.96)
	sb.border_color = Color(0.96, 0.74, 0.24)
	sb.anti_aliasing = false
	sb.set_border_width_all(1)
	sb.border_width_left = 3
	sb.set_corner_radius_all(3)
	sb.set_content_margin_all(7)
	panel.add_theme_stylebox_override("panel", sb)
	root.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	panel.add_child(vbox)

	var top := HBoxContainer.new()
	vbox.add_child(top)
	var title_lbl := Label.new()
	title_lbl.text = "%s — %s" % [stall_title, botanist_name.to_upper()]
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.add_theme_font_size_override("font_size", 7)
	title_lbl.add_theme_color_override("font_color", Color(1.0, 0.82, 0.32))
	top.add_child(title_lbl)

	_wallet_lbl = Label.new()
	_wallet_lbl.add_theme_font_size_override("font_size", 7)
	_wallet_lbl.add_theme_color_override("font_color", Color(0.46, 0.96, 0.62))
	top.add_child(_wallet_lbl)

	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 4)
	vbox.add_child(tab_row)
	_tab_btns.clear()
	var tab_labels: Array[String] = ["BUY", "SELL / TRADE", "BLEND SAP"]
	for idx in range(tab_labels.size()):
		var tb := _make_btn(tab_labels[idx], Color(0.96, 0.74, 0.24))
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cap_i := idx
		tb.pressed.connect(func() -> void:
			_active_tab = cap_i
			_refresh_stall_ui()
		)
		tab_row.add_child(tb)
		_tab_btns.append(tb)

	var close_btn := _make_btn("CLOSE", Color(0.68, 0.34, 0.34))
	close_btn.pressed.connect(func() -> void: close_stall_ui(true))
	tab_row.add_child(close_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	MesozoicUIStyle.style_scroll_container(scroll)
	vbox.add_child(scroll)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 3)
	scroll.add_child(_list_box)

	_feedback_lbl = Label.new()
	_feedback_lbl.text = "Fresh berries, volcanic mulch, honey jars & Amber-Sap Blending!"
	_feedback_lbl.add_theme_font_size_override("font_size", 6)
	_feedback_lbl.add_theme_color_override("font_color", Color(0.76, 0.88, 0.96))
	vbox.add_child(_feedback_lbl)

	_active_tab = 0
	_refresh_stall_ui()
	if not _tab_btns.is_empty():
		_tab_btns[0].call_deferred("grab_focus")


func close_stall_ui(unlock_player: bool = true) -> void:
	if is_instance_valid(_qty_modal):
		_qty_modal.queue_free()
		_qty_modal = null
	if is_instance_valid(_ui_layer):
		_ui_layer.queue_free()
		_ui_layer = null
	if unlock_player and is_instance_valid(_active_player):
		_active_player.set_movement_locked(false)
	if unlock_player:
		stall_closed.emit()


func _open_qty_modal(cfg: Dictionary) -> void:
	if is_instance_valid(_qty_modal):
		return
	var wrapped := cfg.duplicate()
	var orig_cb: Callable = cfg.get("on_confirm", Callable()) as Callable
	wrapped["on_confirm"] = func(qty: int) -> void:
		_qty_modal = null
		if orig_cb.is_valid():
			orig_cb.call(qty)
	_qty_modal = ShopQuantityModal.open_for(self, wrapped)
	_qty_modal.cancelled.connect(func() -> void: _qty_modal = null)


func _refresh_stall_ui() -> void:
	if _list_box == null or GameState == null:
		return
	if is_instance_valid(_wallet_lbl):
		_wallet_lbl.text = GameState.format_pokedollars(GameState.wallet)
	for ch in _list_box.get_children():
		ch.queue_free()

	match _active_tab:
		0:
			for entry in get_buy_catalog():
				var iid := str(entry["item_id"])
				var price := int(entry["price"])
				var unlocked := bool(entry["unlocked"])
				var owned := int(GameState.bag.get(iid, 0))
				var title_s := "%s [%s] (Bag: %d)" % [str(entry["display_name"]).to_upper(), str(entry["tag"]), owned]
				var act_s := GameState.format_pokedollars(price) if unlocked else "LOCKED"
				var cap_id := iid
				var cap_name := str(entry["display_name"])
				var cap_p := price
				_add_row(title_s, str(entry["desc"]), act_s, entry["accent"] as Color, unlocked, func() -> void:
					if GameState != null and GameState.wallet < cap_p:
						_feedback_lbl.text = "Not enough Pokédollars (%s needed)." % GameState.format_pokedollars(cap_p)
						return
					var on_buy := func(qty: int) -> void:
						var res := buy_item(cap_id, qty, cap_p, true)
						_feedback_lbl.text = "Bought %dx %s!" % [qty, cap_name] if bool(res.get("ok", false)) else "Not enough Pokédollars (%s needed)." % GameState.format_pokedollars(cap_p * qty)
						_refresh_stall_ui()
					_open_qty_modal({
						"mode": "buy",
						"item_id": cap_id,
						"item_name": cap_name,
						"unit_price": cap_p,
						"owned": int(GameState.bag.get(cap_id, 0)),
						"on_confirm": on_buy,
					})
				)
		1:
			# Bulk 5 common berries trade
			var c_cnt := _count_common_berries()
			_add_row(
				"TRADE 5 COMMON BERRIES -> 1 RICH VOLCANIC MULCH (Have: %d)" % c_cnt,
				"Swap any 5 Oran-Sap / Cinder-Pecha / Frost-Cheri berries for Volcanic Mulch.",
				"TRADE",
				Color(0.68, 0.44, 0.24),
				c_cnt >= 5,
				func() -> void:
					var res := trade_common_berries_for_supply("rich_volcanic_mulch", true)
					_feedback_lbl.text = "Traded 5 berries for 1 Rich Volcanic Mulch!" if bool(res.get("ok", false)) else "Need 5 common berries!"
					_refresh_stall_ui()
			)
			_add_row(
				"TRADE 5 COMMON BERRIES -> 1 SWEET AMBER-HONEY (Have: %d)" % c_cnt,
				"Swap any 5 common berries for 1 Sweet Amber-Honey jar.",
				"TRADE",
				Color(0.98, 0.74, 0.20),
				c_cnt >= 5,
				func() -> void:
					var res := trade_common_berries_for_supply("sweet_amber_honey", true)
					_feedback_lbl.text = "Traded 5 berries for 1 Sweet Amber-Honey!" if bool(res.get("ok", false)) else "Need 5 common berries!"
					_refresh_stall_ui()
			)
			# Fossilized Sap Chunk 1-for-1 rare berry trade + high-value sell
			var sap_cnt := int(GameState.bag.get("fossilized_sap_chunk", 0))
			if sap_cnt > 0:
				_add_row(
					"SELL FOSSILIZED SAP CHUNK (x%d)" % sap_cnt,
					"Rare golden tree drop — sells for 1,200 Cr each!",
					"+1200 Cr",
					Color(1.0, 0.80, 0.24),
					true,
					func() -> void:
						var on_sell_sap := func(qty: int) -> void:
							sell_item("fossilized_sap_chunk", qty, true)
							_feedback_lbl.text = "Sold %dx Fossilized Sap Chunk for %s!" % [qty, GameState.format_pokedollars(1200 * qty)]
							_refresh_stall_ui()
						_open_qty_modal({
							"mode": "sell",
							"item_id": "fossilized_sap_chunk",
							"item_name": "Fossilized Sap Chunk",
							"unit_price": 1200,
							"owned": int(GameState.bag.get("fossilized_sap_chunk", 0)),
							"on_confirm": on_sell_sap,
						})
				)
				for rbid in RARE_TRADE_BERRIES:
					var cap_r := rbid
					var rnm := str(_get_item_meta(rbid).get("display_name", rbid))
					_add_row(
						"TRADE 1 SAP CHUNK -> 1 %s" % rnm.to_upper(),
						"1-for-1 trade for rare battle berry!",
						"SWAP 1:1",
						Color(0.38, 0.92, 0.58),
						true,
						func() -> void:
							trade_sap_chunk_for_rare_berry(cap_r, true)
							_feedback_lbl.text = "Traded 1 Fossilized Sap Chunk for %s!" % rnm
							_refresh_stall_ui()
					)
			# Sell surplus harvested berries
			for raw_bid in GameState.BERRIES.keys():
				var bid := str(raw_bid)
				var qty := int(GameState.bag.get(bid, 0))
				if qty <= 0:
					continue
				var sp := _get_sell_price(bid)
				var bmeta := _get_item_meta(bid)
				var cap_b := bid
				var cap_bname := str(bmeta.get("display_name", bid))
				var cap_sp := sp
				_add_row(
					"SELL %s (x%d)" % [cap_bname.to_upper(), qty],
					"Sell surplus harvested berries for Pokédollars.",
					"+%d Cr" % sp,
					bmeta.get("accent", Color(0.5, 0.8, 0.9)) as Color,
					true,
					func() -> void:
						var on_sell_b := func(sell_q: int) -> void:
							sell_item(cap_b, sell_q, true)
							_feedback_lbl.text = "Sold %dx %s for %s!" % [sell_q, cap_bname, GameState.format_pokedollars(cap_sp * sell_q)]
							_refresh_stall_ui()
						_open_qty_modal({
							"mode": "sell",
							"item_id": cap_b,
							"item_name": cap_bname,
							"unit_price": cap_sp,
							"owned": int(GameState.bag.get(cap_b, 0)),
							"on_confirm": on_sell_b,
						})
				)
		2:
			var b_cnt := _count_all_berries()
			var h_cnt := int(GameState.bag.get("sweet_amber_honey", 0))
			var can_blend := b_cnt >= 3 and h_cnt >= 1
			_add_row(
				"BLEND AMBER-NECTAR  (3 Berries + 1 Sweet Amber-Honey)",
				"Restores 100%% HP & cures all status conditions in or out of battle! (Have: %d Berries, %d Honey)" % [b_cnt, h_cnt],
				"BLEND",
				Color(0.36, 0.94, 0.64),
				can_blend,
				func() -> void:
					var res := blend_recipe("amber_nectar", true)
					_feedback_lbl.text = "Blended 1 Amber-Nectar!" if bool(res.get("ok", false)) else "Need 3 Berries + 1 Sweet Amber-Honey!"
					_refresh_stall_ui()
			)
			_add_row(
				"BLEND SPICED HONEY BAIT  (3 Berries + 1 Sweet Amber-Honey)",
				"Doubles Rare & Ultra-Rare Honey Tree pulls (including Gildodon!). (Have: %d Berries, %d Honey)" % [b_cnt, h_cnt],
				"BLEND",
				Color(1.0, 0.50, 0.16),
				can_blend,
				func() -> void:
					var res := blend_recipe("spiced_honey_bait", true)
					_feedback_lbl.text = "Blended 1 Spiced Honey Bait!" if bool(res.get("ok", false)) else "Need 3 Berries + 1 Sweet Amber-Honey!"
					_refresh_stall_ui()
			)


func _add_row(title_txt: String, desc_txt: String, action_txt: String, accent: Color, enabled: bool, cb: Callable) -> void:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.10, 0.16, 0.92)
	sb.border_color = accent.darkened(0.25) if enabled else Color(0.28, 0.30, 0.36)
	sb.anti_aliasing = false
	sb.set_border_width_all(1)
	sb.border_width_left = 2
	sb.set_content_margin_all(4)
	pc.add_theme_stylebox_override("panel", sb)
	_list_box.add_child(pc)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	pc.add_child(hb)

	var txt_v := VBoxContainer.new()
	txt_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	txt_v.add_theme_constant_override("separation", 1)
	hb.add_child(txt_v)

	var t_lbl := Label.new()
	t_lbl.text = title_txt
	t_lbl.add_theme_font_size_override("font_size", 6)
	t_lbl.add_theme_color_override("font_color", Color(0.97, 0.95, 0.88) if enabled else Color(0.56, 0.58, 0.64))
	txt_v.add_child(t_lbl)

	var d_lbl := Label.new()
	d_lbl.text = desc_txt
	d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d_lbl.add_theme_font_size_override("font_size", 5)
	d_lbl.add_theme_color_override("font_color", Color(0.72, 0.78, 0.86))
	txt_v.add_child(d_lbl)

	var btn := _make_btn(action_txt, accent)
	btn.custom_minimum_size = Vector2(58.0, 18.0)
	btn.disabled = not enabled
	btn.pressed.connect(cb)
	hb.add_child(btn)


func _make_btn(txt: String, accent: Color) -> Button:
	var b := Button.new()
	b.text = txt
	b.add_theme_font_size_override("font_size", 6)
	var sn := StyleBoxFlat.new()
	sn.bg_color = Color(0.11, 0.14, 0.21, 0.95)
	sn.border_color = accent.darkened(0.20)
	sn.set_border_width_all(1)
	sn.set_corner_radius_all(2)
	sn.set_content_margin_all(3)
	sn.anti_aliasing = false
	var sf := sn.duplicate() as StyleBoxFlat
	sf.bg_color = Color(0.18, 0.22, 0.30, 0.98)
	sf.border_color = Color(1.0, 0.84, 0.32)
	sf.set_border_width_all(2)
	b.add_theme_stylebox_override("normal", sn)
	b.add_theme_stylebox_override("hover", sf)
	b.add_theme_stylebox_override("focus", sf)
	b.add_theme_stylebox_override("pressed", sf)
	b.add_theme_color_override("font_color", Color(0.97, 0.96, 0.90))
	return b


func _show_banner(speaker: String, text: String) -> void:
	if not is_inside_tree():
		return
	if is_instance_valid(_banner_layer):
		_banner_layer.queue_free()
		_banner_layer = null
	HD2DDialogueBox.show_quick_dialogue(self, speaker, text)
