class_name PrimalSpriteAnimator
extends RefCounted

## Exact Section 5 B2W2 Procedural Animation + Horizontal Strip Player for Amber Epoch.
## Guarantees 100% matching animated sprites across Overworld (Sprite3D) and Battle (ArenaView)
## for both multi-frame strips (art/critters/<id>_<state>.png) and single-frame Gen 5 sprites.

var effects_cfg: Dictionary = {}

func _init() -> void:
	if FileAccess.file_exists("res://data/effects.json"):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/effects.json"))
		if parsed is Dictionary:
			effects_cfg = parsed

static func get_strip_frame_count(tex: Texture2D) -> int:
	if tex == null or tex.get_height() <= 0:
		return 1
	return maxi(1, int(tex.get_width() / tex.get_height()))

static func get_frame_region(tex: Texture2D, time_sec: float, fps: float = 8.0) -> Rect2:
	var h := float(tex.get_height())
	var frames := get_strip_frame_count(tex)
	var idx := int(floor(time_sec * fps)) % frames
	return Rect2(float(idx) * h, 0.0, h, h)

## Loads state strip `res://art/critters/<id>_<state>.png`, falling back cleanly to
## `res://assets/sprites/<id>.png` or IF2SpriteLoader so overworld & battle always match!
static func load_species_texture(species_id: String, state_name: String = "idle", is_shiny: bool = false) -> Texture2D:
	var shiny_tag := "_shiny" if is_shiny else ""
	var candidates: PackedStringArray = [
		"res://art/critters/%s_%s%s.png" % [species_id, state_name, shiny_tag],
		"res://art/critters/%s_idle%s.png" % [species_id, shiny_tag],
		"res://assets/sprites/%s.png" % species_id,
	]
	for p in candidates:
		if ResourceLoader.exists(p):
			return load(p)
	return null

## Computes exact Section 5.3 procedural transform anchored at bottom-center (feet).
func compute_pose(gait_name: String, sim_time: float, bob_offset: float, face: float, state: Dictionary, is_single_frame: bool) -> Dictionary:
	var gaits: Dictionary = effects_cfg.get("gaits", {})
	var g: Dictionary = gaits.get(gait_name, gaits.get("walk", {}))
	var live_mult := 1.6 if is_single_frame else 1.15
	var phase := sim_time + bob_offset

	var hover := float(g.get("hover", 0.0))
	if hover > 0.0:
		hover += sin(phase * float(g.get("hover_speed", 2.2))) * float(g.get("hover_amp", 3.5))

	var scale_x := face
	var scale_y := 1.0
	var bob := -hover
	var sway := 0.0

	# 1. Idle Breathing
	var br_spd := float(g.get("breath_speed", 2.2))
	var br_amt := maxf(0.038, float(g.get("breath_amount", 0.04)))
	var br := sin(phase * br_spd) * br_amt * live_mult
	scale_x = face * (1.0 - br * 0.55)
	scale_y = 1.0 + br
	bob -= maxf(0.0, br) * 24.0
	sway = sin(phase * 1.4) * 0.028

	# Wingbeat flutter for flying dinos / Quetzalquaza
	if g.has("wingbeat"):
		var wb := sin(phase * float(g.get("wing_speed", 14.0))) * float(g["wingbeat"])
		scale_y += wb
		bob -= wb * 10.0

	# 2. Moving gait
	if state.get("moving", false):
		var m_spd := float(g.get("move_speed", 10.0))
		var st := absf(sin(phase * m_spd))
		bob -= st * float(g.get("move_height", 2.0)) * live_mult
		sway = sin(phase * m_spd) * maxf(0.055, float(g.get("move_sway", 0.05))) + float(g.get("move_lean", 0.0)) * face
		if g.has("land_squash") and st < 0.18:
			var sq := float(g["land_squash"])
			scale_x *= (1.0 + sq)
			scale_y *= (1.0 - sq)
		if g.has("wave"):
			scale_x *= (1.0 + sin(phase * m_spd) * float(g["wave"]))

	# 3. Combat Poses (windup -> lunge/dash -> guard -> hit recoil)
	if state.get("windup", false):
		scale_x = face * 1.12
		scale_y = 0.88
		sway -= 0.10 * face
	elif state.get("dash", false):
		scale_x = face * 1.25
		scale_y = 0.85
		sway += 0.14 * face
	elif state.get("lunge", false):
		scale_x = face * 1.14
		scale_y = 0.90
		sway += 0.14 * face
	elif state.get("guard", false):
		scale_x = face * 1.06
		scale_y = 0.92
		bob += 1.5

	var flash_t := float(state.get("flash", 0.0))
	var flash_alpha := 0.0
	if flash_t > 0.0:
		var hk := clampf(flash_t / 0.16, 0.0, 1.0)
		scale_x *= lerpf(1.0, 1.24, hk)
		scale_y *= lerpf(1.0, 0.78, hk)
		sway -= 0.16 * face * hk
		flash_alpha = 0.85 * hk

	# 4. Status tints & posture
	var tint := Color.WHITE
	var statuses: Dictionary = state.get("statuses", {})
	if statuses.has("freeze"):
		tint = Color(0.72, 0.93, 1.0, 1.0)
	elif statuses.has("burn"):
		tint = Color(1.0, 0.75, 0.60, 1.0)
	elif statuses.has("poison"):
		tint = Color(0.85, 0.70, 1.0, 1.0)
	if statuses.has("sleep"):
		scale_y *= 0.92
	if statuses.has("daze"):
		sway += sin(sim_time * 4.0) * 0.12

	var shadow_scale := 1.0 - clampf(hover / 64.0, 0.0, 0.45)
	return {
		"scale": Vector2(scale_x, scale_y),
		"bob": bob,
		"sway": sway,
		"hover": hover,
		"shadow_scale": shadow_scale,
		"tint": tint,
		"flash_alpha": flash_alpha,
	}
