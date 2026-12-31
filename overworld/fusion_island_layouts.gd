extends RefCounted

# Coordinates are tile corners. Following a path paints both the visible deck
# and the walkable tiles used by the water and cliff collision builder.
const ROUTES := {
	"prism_shoreline": [
		[[1,18],[11,18],[17,15],[23,15],[29,18],[37,18],[43,16],[49,18]],
		[[25,16],[25,1]], [[30,18],[36,12],[38,12]],
		[[15,16],[14,22]], [[33,18],[33,22]]
	],
	"helix_atoll": [
		[[25,33],[25,28],[21,24],[21,18],[25,14],[25,1]],
		[[25,14],[29,12],[35,12],[39,12]],
		[[21,18],[16,18],[12,14],[12,11]], [[14,16],[7,16]],
		[[21,20],[27,21],[33,18],[49,18]], [[26,21],[26,26],[24,27]]
	],
	"caldera_arch": [
		[[1,18],[10,18],[17,21],[24,18],[25,1]],
		[[10,18],[10,11]], [[24,18],[33,18],[39,12],[39,10]],
		[[32,18],[32,21],[28,26],[23,26],[18,22]]
	],
	"glacier_vault": [
		[[1,18],[14,18],[19,15],[24,15],[28,18],[49,18]],
		[[25,1],[25,8],[22,11],[22,16]], [[12,18],[12,11]],
		[[25,17],[25,33]], [[36,18],[36,10]], [[36,18],[36,20]],
		[[17,17],[20,21],[20,26]]
	],
	"umbra_crypt": [
		[[1,18],[15,18],[19,14],[31,14],[35,18],[35,22],[31,26],[21,26],[17,22],[17,17]],
		[[25,1],[25,14]], [[25,26],[25,33]], [[34,17],[40,11]],
		[[17,20],[35,20]], [[25,14],[25,26]]
	],
	"apex_distortion_spire": [
		[[10,35],[10,30],[18,30],[26,22],[34,30],[42,30],[42,35]],
		[[26,35],[26,10]], [[12,11],[12,14],[18,19],[34,19],[40,14],[40,11]],
		[[16,15],[21,11],[31,11],[36,15]]
	],
}

static func _water(id: String, x: float, y: float) -> bool:
	match id:
		"prism_shoreline":
			var arc := Vector2((x - 14) / 9, (y - 25) / 7).length()
			return (arc < 0.99 and (x < 8 or x > 20 or y < 23) and (absf(x - 14) > 2 or y < 22)) or y < 5 + 1.2 * sin(x * 0.5) or (x > 21 and x < 30 and y > 19 + 2 * sin(x * 0.68)) or (x > 43 and y < 22)
		"helix_atoll":
			return absf(x - (27.2 + sin(y * 0.46) * 2.5)) < 1.8 and y > 6 and y < 28
		"glacier_vault":
			var fault := 24 + 3 * sin(y * 0.43)
			return absf(x - fault) < 4.2 or (x > 39 and x < 44 and y > 20 and y < 28) or (y < 6 and x > 5)
		"caldera_arch":
			return absf(x - (19 + 2 * sin(y * 0.7))) < 1.7 and y < 21 or (x > 24 and x < 33 and y > 22 + 2 * sin(x * 0.33) and y < 30)
		"umbra_crypt":
			var d := absf(x - 25) + absf(y - 20)
			return (d > 11 and d < 15 and y < 20) or (x > 29 and y > 24 and x - y < 10)
		"apex_distortion_spire":
			var radius := Vector2((x - 26) / 9, (y - 16) / 7).length()
			return (radius > 0.65 and radius < 1.01) or (y > 27 and absf(x - 26) > 5 and absf(x - 26) < 12)
	return false


static func paint(zone) -> void:
	var id: String = zone.zone_id
	for x in range(2, zone.map_tiles_w - 2):
		for y in range(2, zone.map_tiles_h - 2):
			if _water(id, x + 0.5, y + 0.5):
				zone.ground_layer.set_cell(Vector2i(x, y), 0, zone.ATLAS_TILE_WATER)
	for route in ROUTES[id]:
		for i in range(1, route.size()):
			var a := Vector2(route[i-1][0], route[i-1][1])
			var b := Vector2(route[i][0], route[i][1])
			var n := ceili(a.distance_to(b) * 2)
			for k in range(n + 1):
				var p := Vector2i(a.lerp(b, float(k) / n).round())
				for dx in range(-1, 2):
					for dy in range(-1, 2):
						var cell := p + Vector2i(dx, dy)
						if cell.x < 0 or cell.y < 0 or cell.x >= zone.map_tiles_w or cell.y >= zone.map_tiles_h:
							continue
						var bridge: bool = zone.ground_layer.get_cell_atlas_coords(cell) == zone.ATLAS_TILE_WATER
						zone.detail_layer.set_cell(cell, 0, zone.ATLAS_TILE_SKYBRIDGE if bridge else zone.ATLAS_TILE_ROAD)
	for warp in zone.warps_root.get_children():
		if warp is Area2D:
			zone._carve_border_opening(warp.position, zone.ATLAS_TILE_ROAD)
