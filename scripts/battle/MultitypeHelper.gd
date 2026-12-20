class_name MultitypeHelper
extends RefCounted

# Maps held Plate relic ID -> [Type, [primary_hex, secondary_hex, core_hex]]
const PLATE_TABLE: Dictionary = {
	"flame_plate":  { "type": "fire",     "palette": ["#D92638", "#FF7B00", "#FFF3B0"] },
	"splash_plate": { "type": "water",    "palette": ["#0077B6", "#48CAE4", "#E6FFF9"] },
	"zap_plate":    { "type": "electric", "palette": ["#FFD166", "#63E2FF", "#FFFFFF"] },
	"meadow_plate": { "type": "grass",    "palette": ["#2EC4B6", "#70E000", "#EEFF9E"] },
	"icicle_plate": { "type": "ice",      "palette": ["#3A86FF", "#90E0EF", "#FFFFFF"] },
	"fist_plate":   { "type": "fighting", "palette": ["#9D0208", "#E85D04", "#FFE699"] },
	"toxic_plate":  { "type": "poison",   "palette": ["#7B2CBF", "#B5179E", "#FFD6FF"] },
	"earth_plate":  { "type": "ground",   "palette": ["#7F4F24", "#C88A1E", "#FFF1A8"] },
	"sky_plate":    { "type": "flying",   "palette": ["#4CC9F0", "#90E0EF", "#FFFFFF"] },
	"mind_plate":   { "type": "psychic",  "palette": ["#E040FB", "#FF4D6D", "#FFE5EC"] },
	"insect_plate": { "type": "bug",      "palette": ["#55A630", "#AACC00", "#F4FFF8"] },
	"stone_plate":  { "type": "rock",     "palette": ["#6C584C", "#A98467", "#F8F4EC"] },
	"spooky_plate": { "type": "ghost",    "palette": ["#240046", "#7B2CBF", "#E0AAFF"] },
	"draco_plate":  { "type": "dragon",   "palette": ["#3A0CA3", "#4361EE", "#72EFDD"] },
	"dread_plate":  { "type": "dark",     "palette": ["#161224", "#4A4E69", "#C0C8D8"] },
	"iron_plate":   { "type": "steel",    "palette": ["#5C677D", "#C0C8D8", "#FFFFFF"] },
	"pixie_plate":  { "type": "fairy",    "palette": ["#FF4D6D", "#FF8FA3", "#FFF5EE"] }
}

const DEFAULT_JUDGMENT_PALETTE_HEX: Array[String] = ["#E6B800", "#FFF6C4", "#FFFFFF"]


static func is_plate(held_item_id: String) -> bool:
	return PLATE_TABLE.has(held_item_id.strip_edges().to_lower())


static func resolve_arceus_type(held_item_id: String) -> String:
	var key := held_item_id.strip_edges().to_lower()
	return str(PLATE_TABLE[key]["type"]) if PLATE_TABLE.has(key) else "normal"


static func resolve_arceus_display_type(held_item_id: String) -> String:
	return resolve_arceus_type(held_item_id).capitalize()


static func resolve_judgment_palette(held_item_id: String) -> Array[Color]:
	var key := held_item_id.strip_edges().to_lower()
	var hexes: Array = PLATE_TABLE[key]["palette"] if PLATE_TABLE.has(key) else DEFAULT_JUDGMENT_PALETTE_HEX
	var out: Array[Color] = []
	for h in hexes:
		out.append(Color(str(h)))
	return out


static func extract_held_item_id(battler: Variant) -> String:
	if battler == null:
		return ""
	if battler is Dictionary:
		var d := battler as Dictionary
		return str(d.get("held_item", d.get("held_relic", ""))).strip_edges().to_lower()
	if battler is Object and is_instance_valid(battler):
		var obj := battler as Object
		if obj.has_method("get_held_item_id"):
			return str(obj.call("get_held_item_id")).strip_edges().to_lower()
		if "held_item" in obj:
			return str(obj.get("held_item")).strip_edges().to_lower()
		if "held_relic" in obj:
			return str(obj.get("held_relic")).strip_edges().to_lower()
	return ""
