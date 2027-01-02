extends RefCounted

# Land cover, crest, then four surveyed centre lines and four half-widths
# from the south landing to the guardian. The last field is a local landmark.
const MAPS := {
	"articuno": "ice wing 2576 2532 glacial_iceberg",
	"zapdos": "grid bolt 7325 2242 power_generator",
	"moltres": "lava wing 8643 4325 magma_vent",
	"mewtwo": "pool eye 3267 3423 psychic_rock_shard",
	"mew": "grove leaf 7634 2534 faraway_moss_tablet",
	"articuno_galar": "ice crescent 2767 4234 dyna_giant_tree_bough",
	"zapdos_galar": "grass bolt 3824 2323 dyna_giant_tree_bough",
	"moltres_galar": "shore scythe 8273 3253 southern_palm_frond",
	"raikou": "ash bolt 7252 2423 burned_timber_pillar",
	"entei": "ash crown 3674 5242 white_flame_plume",
	"suicune": "pool fan 8733 2334 burned_timber_pillar",
	"lugia": "deep fan 2847 3242 waterfall_spray",
	"ho_oh": "roof wing 7563 4353 pagoda_eave",
	"celebi": "grove seed 2236 3424 ilex_wood_shrine",
	"regirock": "sand fist 7347 4253 braille_tablet",
	"regice": "ice shard 8224 2342 braille_tablet",
	"registeel": "grid hex 3663 3425 braille_tablet",
	"latias": "shore wing 2743 4322 southern_tablet",
	"latios": "shore wing 6387 2352 southern_palm_frond",
	"kyogre": "deep fan 2685 2524 waterfall_spray",
	"groudon": "lava fist 7246 4224 magma_vent",
	"rayquaza": "sky coil 2683 2342 sky_dragon_balustrade",
	"jirachi": "star sun 7725 3243 wish_ribbon_stone",
	"deoxys": "shore delta 3527 2343 birth_meteorite",
	"uxie": "ice eye 2374 4432 lake_psychic_orb",
	"mesprit": "pool seed 8625 3244 lake_psychic_orb",
	"azelf": "deep shard 4737 5324 lake_psychic_orb",
	"dialga": "marble gear 3572 4324 spear_broken_col",
	"palkia": "star eye 7283 2425 spatial_fracture",
	"giratina": "void rift 2728 3232 distortion_crag",
	"heatran": "lava hex 7824 4235 magma_vent",
	"regigigas": "ice fist 6632 5443 braille_tablet",
	"cresselia": "shore crescent 8764 2424 lunar_feather",
	"manaphy": "pool droplet 2436 3543 waterfall_spray",
	"phione": "pool fan 6327 4223 ultra_jelly_crystal",
	"darkrai": "void eclipse 2347 4232 dead_gnarled_tree",
	"shaymin": "grass leaf 7342 4524 gracidea_cluster",
	"arceus": "marble sun 5654 4345 marble_pillar",
	"rotom": "wood bolt 3836 3242 old_chateau_crt_tv",
	"victini": "roof delta 5742 3245 victini_v_spark",
	"volcarona": "sand sun 2625 4354 relic_hieroglyph_pillar",
	"cobalion": "pool crown 4762 4242 mistralton_vein_pillar",
	"terrakion": "ash ram 7427 3442 spear_broken_col",
	"virizion": "grass leaf 3286 2344 organic_canopy",
	"tornadus": "sky coil 7413 2453 organic_cloud",
	"thundurus": "sky bolt 8263 3432 electric_arc_gold",
	"landorus": "grass fan 3568 3245 abundant_stone_shrine",
	"keldeo": "shore crown 8236 2345 southern_tablet",
	"meloetta": "wood coil 2457 2435 castelia_spotlight",
	"genesect": "grid wing 7764 4233 p2_cryo_tube",
	"reshiram": "marble wing 2864 3424 white_flame_plume",
	"zekrom": "grid bolt 8372 4323 electric_arc_gold",
	"kyurem": "ice rift 8247 4234 glacial_iceberg",
	"xerneas": "grove crown 6367 2344 gracidea_cluster",
	"yveltal": "void wing 3742 4523 dead_gnarled_tree",
	"zygarde": "ash hex 2527 3523 zygarde_hex_cluster",
	"diancie": "pool shard 7384 2442 diancie_diamond",
	"hoopa": "sand eye 8246 2245 hoopa_gold_ring",
	"volcanion": "lava gear 3728 3424 steam_geyser_plume",
	"tapu_koko": "roof beak 7362 2343 ziggurat_serpent_pillar",
	"tapu_lele": "shore seed 2567 3325 gracidea_cluster",
	"tapu_bulu": "grove fist 7368 4423 abundant_stone_shrine",
	"tapu_fini": "deep crescent 3287 3422 shadow_lantern_alola",
	"solgaleo": "marble sun 3826 4245 marble_balustrade",
	"lunala": "star crescent 7423 2425 lunar_feather",
	"necrozma": "void shard 7238 3225 prism_shard_beam",
	"type_null": "grid collar 7264 4253 p2_cryo_tube",
	"silvally": "grid crown 3785 2345 zygarde_hex_cluster",
	"cosmog": "star seed 2448 2533 organic_cloud",
	"cosmoem": "star gear 7826 4234 observatory_astrolabe",
	"magearna": "wood cog 3672 2253 observatory_astrolabe",
	"meltan": "grid hex 2775 4232 power_generator",
	"melmetal": "lava hex 6258 3454 magma_vent",
	"marshadow": "wood rift 8264 4233 shadow_lantern_alola",
	"zeraora": "ash bolt 2846 2332 electric_arc_gold",
	"nihilego": "deep shard 3684 3523 ultra_jelly_crystal",
	"buzzwole": "grove bicep 7326 5324 organic_canopy",
	"pheromosa": "sand shard 7346 2324 diancie_diamond",
	"xurkitree": "grid wire 2836 2543 ultra_coil_tree",
	"celesteela": "ash delta 7642 3523 steam_geyser_plume",
	"kartana": "grove shard 3528 2422 origami_bonsai",
	"guzzlord": "void fist 2748 4523 ruin_streetlamp",
	"stakataka": "ash gear 8634 3445 distortion_parapet",
	"blacephalon": "grass sun 2763 2423 prism_shard_beam",
	"poipole": "star vial 6328 3252 tera_hex_spire",
	"naganadel": "void crown 3837 2324 synapse_spire_monolith",
	"zacian": "grove shard 2237 4324 slumbering_sword_shield",
	"zamazenta": "grove hex 8873 5234 slumbering_sword_shield",
	"eternatus": "void coil 8373 3232 dynamax_beam_red",
	"kubfu": "wood fist 5437 3235 tower_scroll_waters",
	"urshifu": "shore fist 2876 4323 tower_scroll_waters",
	"zarude": "grove vine 7723 3324 organic_canopy",
	"regieleki": "grid spokes 3726 2432 electric_arc_gold",
	"regidrago": "ash crown 7683 4234 braille_tablet",
	"glastrier": "ice lance 3774 4423 crown_royal_banner",
	"spectrier": "void crown 6338 2342 spirit_flame_blue_orange",
	"calyrex": "marble seed 3647 3345 crown_royal_banner",
	"enamorus": "pool leaf 8526 3524 gracidea_cluster",
	"wo_chien": "grove coil 3874 2453 ruin_seal_stake",
	"chien_pao": "ice shard 8253 3423 ruin_seal_stake",
	"ting_lu": "sand crown 6384 4524 ruin_seal_stake",
	"chi_yu": "lava fan 2863 2343 ruin_seal_stake",
	"koraidon": "ash wing 2348 4433 paradox_energy_rift",
	"miraidon": "grid coil 8724 2342 tera_hex_spire",
	"ogerpon": "grove eye 7286 4332 oni_stone_lantern",
	"okidogi": "wood clasp 2638 4432 kitakami_torii_pillar",
	"munkidori": "roof coil 8726 3523 oni_stone_lantern",
	"fezandipiti": "roof fan 2562 2434 autumn_maple_leaf",
	"pecharunt": "wood seed 7782 2343 oni_stone_lantern",
	"walking_wake": "pool sail 2368 4235 waterfall_spray",
	"iron_leaves": "grid leaf 6348 2543 zygarde_hex_cluster",
	"gouging_fire": "lava crown 6283 3524 white_flame_plume",
	"raging_bolt": "ash bolt 2762 4325 electric_arc_gold",
	"iron_boulder": "grid fist 3782 4254 tera_hex_spire",
	"iron_crown": "grid antler 6278 3425 prism_shard_beam",
	"terapagos": "star hex 8537 4325 tera_hex_spire",
	"fulguiraptor": "grid talon 2826 2423 electric_arc_gold",
	"pyrotitan": "lava crown 7382 5434 magma_vent",
	"zephyrodon": "sky wing 2672 2345 organic_cloud",
	"kretaclaw": "ash rift 8173 4323 spear_broken_col",
	"glaciopleur": "ice fan 3886 2534 glacial_iceberg",
	"mireloth": "pool coil 7214 3425 dead_gnarled_tree",
	"sylvasaur": "grove leaf 3658 4532 organic_canopy",
	"bronzolith": "ash gear 8426 3425 relic_hieroglyph_pillar",
	"aetherwing": "sky feather 7361 2324 sky_floating_crag",
	"ochregeist": "sand rift 1674 3423 spirit_flame_blue_orange",
	"ambrix": "sand coil 8327 2534 meteorite_shard_gold",
	"chicxulux": "void sun 2716 3245 birth_meteorite",
	"accordia": "marble gear 7385 4235 ziggurat_serpent_pillar",
	"ignition_fossil": "lava delta 6274 3324 magma_vent",
	"conduit_fossil": "grid fuse 3617 2343 ultra_coil_tree",
	"extinction_fossil": "void delta 8427 3523 meteorite_shard_cyan",
	"shadow_lugia": "void fan 7136 2342 distortion_monolith",
	"shadow_ho_oh": "roof crescent 2385 3324 shadow_lantern_alola",
	"primal_dialga": "ash gear 7217 2434 temporal_rift_ring",
	"armored_mewtwo": "grid eye 5371 4523 p2_cryo_tube",
	"crystal_onix": "pool coil 2671 2243 diancie_diamond",
	"enamorus_incarnate": "grass seed 8623 4323 gracidea_cluster",
	"keldeo_ordinary": "grass horn 3265 2434 waterfall_spray",
	"landorus_incarnate": "grove plume 6147 4352 abundant_stone_shrine",
	"shaymin_land": "grove bloom 7682 3544 gracidea_cluster",
	"thundurus_incarnate": "grid bolt 7184 4322 ultra_coil_tree",
	"tornadus_incarnate": "sky eye 2678 3242 organic_cloud",
	"urshifu_single_strike": "wood fist 4613 4234 tower_scroll_darkness",
	"zygarde_50": "pool hex 3872 3534 zygarde_hex_cluster",
	"great_tusk": "ash crescent 6431 5234 distortion_crag",
	"scream_tail": "pool eye 6273 4523 lake_psychic_orb",
	"brute_bonnet": "grove seed 7386 3425 origami_bonsai",
	"flutter_mane": "star feather 1673 2234 amethyst_cluster",
	"slither_wing": "sand wing 7138 4235 organic_canopy",
	"sandy_shocks": "sand magnet 2816 2334 electric_arc_gold",
	"roaring_moon": "deep crescent 4186 2345 waterfall_spray",
	"dragonite": "shore coil 3725 3432 southern_palm_frond",
	"tyranitar": "ash crag 7316 4532 distortion_crag",
	"regipyre": "lava sun 8137 3244 braille_tablet",
	"regitide": "deep hex 3825 2335 braille_tablet",
	"regiflora": "grove seed 6128 4532 faraway_moss_tablet",
	"regibrawl": "roof knuckle 2548 3325 braille_tablet",
	"regivenom": "pool rift 6281 2423 amethyst_cluster",
	"regiterra": "sand hex 8265 4354 relic_hieroglyph_pillar",
	"regigale": "sky gear 3187 3242 sky_pillar_col",
	"regipsyche": "star eye 7348 2435 observatory_astrolabe",
	"regichitin": "sand wing 2637 4324 meteorite_shard_gold",
	"regiwraith": "void veil 8714 3522 spirit_flame_blue_orange",
	"regiumbra": "void crescent 6138 3234 distortion_monolith",
	"regifae": "star sun 3724 2542 diancie_diamond",
	"lapras": "deep feather 2736 5243 glacial_iceberg",
	"quetzalquaza": "marble feather 8274 3425 ziggurat_serpent_pillar",
}

# Left and right banks of each crest, read from the far edge to the player.
const CRESTS := {
	"veil":[1,4,7,8,9,6,8,8,8],
	"knuckle":[8,9,7,9,7,7,6,8,5],
	"crag":[2,4,7,6,8,6,8,8,5],
	"magnet":[9,8,5,6,9,9,8,6,2],
	"bloom":[3,4,9,6,9,7,9,4,2],
	"plume":[5,4,5,9,9,9,6,5,2],
	"horn":[1,2,3,5,8,9,8,6,3],
	"fuse":[2,3,4,7,9,6,4,3,9],
	"talon":[7,5,7,9,8,7,5,4,1],
	"antler":[9,6,4,8,9,9,7,5,3],
	"sail":[1,9,8,5,7,8,6,4,2],
	"clasp":[7,8,7,7,9,8,6,8,5],
	"lance":[1,3,4,8,8,8,8,5,2],
	"spokes":[7,7,7,2,9,8,7,7,4],
	"vine":[4,3,7,8,5,9,6,2,5],
	"vial":[3,4,3,5,9,9,5,4,2],
	"wire":[3,4,6,8,6,4,6,4,8],
	"bicep":[9,8,8,7,5,5,8,8,4],
	"cog":[5,8,5,7,9,7,5,8,5],
	"collar":[8,8,7,7,8,7,7,8,7],
	"beak":[1,2,8,5,7,9,8,4,2],
	"ram":[9,6,7,8,8,6,6,5,4],
	"eclipse":[7,6,5,6,5,9,7,4,8],
	"droplet":[1,3,4,6,7,9,8,6,5],
	"scythe":[1,4,5,9,8,6,3,4,2],
	"wing":[1,6,5,10,7,8,4,5,2],
	"bolt":[3,6,4,8,6,10,5,7,2],
	"eye":[2,5,7,9,11,9,7,5,2],
	"leaf":[1,4,6,8,9,7,6,4,2],
	"crescent":[9,10,9,8,7,6,6,6,8],
	"crown":[7,6,10,8,7,7,8,6,5],
	"fan":[4,8,11,9,10,7,6,4,3],
	"fist":[6,9,9,7,10,9,7,5,5],
	"seed":[2,5,6,7,7,8,7,5,3],
	"shard":[1,4,6,7,10,8,5,4,2],
	"hex":[5,6,7,8,9,8,7,6,5],
	"coil":[6,8,7,6,8,9,7,5,3],
	"sun":[2,7,6,9,7,9,6,7,2],
	"delta":[1,2,4,5,6,7,8,9,10],
	"gear":[6,6,9,7,10,7,9,6,6],
	"rift":[5,7,5,9,8,6,8,5,4],
	"feather":[1,4,7,6,9,7,5,6,2]
}

# Walkway, surrounding terrain (or open sky), stone and bank colours.
const SURFACES := {
	"ice":["carved_masonry_hd2d","water_bw2","a9dfed","5687a9"],
	"grid":["lab_obsidian_deck","ancient_basalt_arena","adbcca","384b67"],
	"lava":["ancient_basalt_arena","lava_fissure_hd2d","ba8e76","fa763b"],
	"pool":["stone_ruin_bw2","water_bw2","98bcb9","4b959c"],
	"deep":["mossy_cobble_hd2d","water_bw2","a8bccf","325580"],
	"shore":["bridge_planks_bw2","water_bw2","efcda1","51bec9"],
	"ash":["ancient_basalt_arena","cliff_rock_bw2","bb9286","5b4a50"],
	"roof":["bridge_planks_bw2","terracotta_roof_hd2d","ed996e","994942"],
	"grove":["mossy_cobble_hd2d","lush_grass_hd2d","aec993","69ac64"],
	"grass":["lush_grass_hd2d","mossy_cobble_hd2d","b3dc85","649d67"],
	"wood":["bridge_planks_bw2","carved_masonry_hd2d","edc194","725653"],
	"sand":["stone_ruin_bw2","cliff_rock_bw2","f2c690","b97648"],
	"sky":["carved_masonry_hd2d","","d4cfc2","6f8eb6"],
	"star":["stone_ruin_bw2","","aaa7d3","534884"],
	"marble":["carved_masonry_hd2d","","f1e0be","b4b6d4"],
	"void":["lab_obsidian_deck","","917ea3","533f77"]
}

const ART := "res://assets/tiles/legendary_domains/"
const TILE := "res://assets/tiles/bw2/"
var species: String
var land: String
var crest: String
var landmark: String
var road: Array[Vector3] = []
var summit: Array[Vector3] = []
var rise: float
var dye: Color
var compact: bool

# A section is (left x, right x, z). Actor movement samples these same edges.
func _init(id: String, accent: Color, sanctuary := false, stairs := false) -> void:
	species = id
	compact = sanctuary
	dye = accent
	var fields := str(MAPS.get(id,"ash hex 5456 3333 faraway_moss_tablet")).split(" ")
	land = fields[0]
	crest = fields[1]
	landmark = fields[4]
	rise = 0.66 if compact else (1.05 if stairs else (0.12 if land in ["grass","grove","shore","pool"] else 0.34))
	var center_z := -2.55 if compact else -5.2
	var crown: Array = CRESTS[crest]
	var bias := (float(fields[2][3])-5.0)*0.12
	var skew := (float(fields[2][0])-5.0)*0.09
	for i in 9:
		var r := float(crown[i])*0.54
		var drift := bias*(i-4)
		if crest in ["coil","rift","bolt","feather"]:
			drift += sin(i*1.55)*0.81
		elif crest == "crescent":
			drift = absf(i-4.0)*bias*1.42
			r -= absf(i-4.0)*0.44
		if compact:
			drift *= 0.72
		var left := drift-r*(1-skew)
		var right := drift+r*(1+skew)
		if i in [2,3,4,5,6]:
			var minimum := sqrt(maxf(0,5.82-pow((i-4)*0.98,2)))
			left = minf(left,-minimum)
			right = maxf(right,minimum)
		if i >= 6:
			left = minf(left,-1.72)
			right = maxf(right,1.72)
		summit.append(Vector3(left,right,center_z + (i-4)*0.98))
	road.append(Vector3(-2.25,2.25,9.6))
	road.append(Vector3(-2.32,2.32,6.8))
	for i in 4:
		var x := (float(fields[2][i])-5.0)*(-0.39 if compact else 0.54)
		var w := (0.85 if compact else 0.42) + float(fields[3][i])*0.38
		road.append(Vector3(x-w,x+w,5.24-i*1.58))
	road.append(Vector3(-1.62,1.62,-1.28))
	if compact:
		for i in road.size():
			road[i].z = 0.86 + (road[i].z+1.28)*0.54
			road[i].x *= 0.86
			road[i].y *= 0.86


func banks(z: float) -> Vector2:
	for i in range(1,road.size()):
		var a := road[i-1]
		var b := road[i]
		if z >= b.z:
			var u := clampf((a.z-z)/(a.z-b.z),0,1)
			return Vector2(lerpf(a.x,b.x,u),lerpf(a.y,b.y,u))
	return Vector2(-1.62,1.62)


func elevation(z: float) -> float:
	var t := clampf(inverse_lerp(5.2 if compact else 6.8,1.36 if compact else -1.28,z),0,1)
	return rise*t


func _mat(tile: String, tint: Color, light := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.91
	if tile != "":
		m.albedo_texture = load(TILE+tile+".png")
	m.albedo_color = tint
	if light > 0:
		m.emission_enabled = true
		m.emission = tint
		m.emission_energy_multiplier = light
		m.emission_texture = m.albedo_texture
	return m


# Draw the top, inlay and exposed rock face in a single mesh per span.
func _strip(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, side := false) -> void:
	for v: Vector3 in [a,b,c,c,b,d]:
		st.set_uv(Vector2(v.x+v.z,v.y)*0.58 if side else Vector2(v.x,v.z)*0.48)
		st.set_normal(Vector3.UP if not side else Vector3.FORWARD)
		st.add_vertex(v)


func _span(parent: Node3D, rows: Array[Vector3], path: bool, mats: Array, battle := false) -> void:
	var piece := MeshInstance3D.new()
	piece.name = "Causeway" if path else "Crest_" + crest
	var mesh := ArrayMesh.new()
	var bevel := 0.18 if path else 0.26
	var depth := 0.68 if path else 1.42
	# Preserve the original centres, heights and contact points of the moving
	# platforms. The outer lip widens slightly between survey points.
	var ledges: Array[Vector3] = [rows[0]]
	for i in range(1, rows.size()):
		var a := rows[i - 1]
		var b := rows[i]
		if not battle and land not in ["grid", "void", "sky", "marble"]:
			for j in range(1, 5):
				var t := j * 0.2
				var v := a.lerp(b, t)
				var rim := (0.13 + 0.063 * cos(3.7 * v.z)) * sin(PI * t)
				ledges.append(v + Vector3(-rim, rim * 0.85, 0))
		ledges.append(b)
	# Road samples run towards the summit, while the crest runs towards the camera.
	# Give both the same winding so single-sided surfaces face up along the entire span.
	if ledges.front().z > ledges.back().z:
		ledges.reverse()
	for band in 3:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_material(mats[band])
		var prev: Array[Vector3] = []
		for q in ledges:
			var y := elevation(q.z) - 0.006 if path else rise
			var l := Vector3(q.x,y,q.z)
			var r := Vector3(q.y,y,q.z)
			var offset := Vector3.RIGHT*bevel
			var now: Array[Vector3] = [l-Vector3.UP*depth, l-Vector3.UP*0.055, l+offset,
				l+offset*1.46,r-offset*1.46,r-offset,r-Vector3.UP*0.055,r-Vector3.UP*depth]
			if not prev.is_empty():
				for j: int in [[3],[1,5],[0,2,4,6]][band]:
					_strip(st,prev[j],prev[j+1],now[j],now[j+1],j==0 or j==6)
			if band == 2 and not battle and (q == rows.front() or q == rows.back()):
				_strip(st,l,r,now[0],now[7],true)
			prev = now
		st.commit(mesh)
	piece.mesh = mesh
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(piece)


# Cliff shelves frame the route from the approach camera. Keep tall silhouettes
# outside the approach and leave the middle of the horizon clear for the reveal.
const HORIZON := {
	"ice":["giant_chasm","glacial_iceberg","amethyst_cluster"],
	"pool":["lake_grotto","waterfall_spray","psychic_rock_shard"],
	"deep":["whirl_islands","ultra_jelly_crystal","waterfall_spray"],
	"shore":["southern_island","southern_palm_frond","southern_tablet"],
	"grass":["flower_paradise","gracidea_cluster","origami_bonsai"],
	"grove":["forest_of_focus","organic_canopy","gracidea_cluster"],
	"grid":["kanto_power_plant","power_generator","electric_arc_gold"],
	"wood":["alolan_dojo_courtyard","tower_scroll_waters","oni_stone_lantern"],
	"roof":["bell_tower","pagoda_eave","kitakami_torii_pillar"],
	"ash":["stark_mountain","distortion_crag","burned_timber_pillar"],
	"lava":["cave_of_origin_magma","magma_vent","steam_geyser_plume"],
	"sand":["relic_castle","relic_hieroglyph_pillar","meteorite_shard_gold"],
	"sky":["sky_pillar_summit","sky_floating_crag","organic_cloud"],
	"star":["lake_sunne_moone","prism_shard_beam","meteorite_shard_cyan"],
	"void":["distortion_world","distortion_crag","spatial_fracture"],
	"marble":["hall_of_origin","marble_pillar","marble_balustrade"]
}


func dress_banks(parent: Node3D) -> void:
	var kit: Array = HORIZON[land]
	var garden := land in ["grass","grove","shore"]
	var suspended := land in ["star","sky","marble","void"]
	var cap_tint := Color(SURFACES[land][2])
	var stone := _rock(cap_tint.darkened(0.37), true, true)
	var rim := _rock(cap_tint.darkened(0.18), true, true)
	var cap := _rock(Color("#75a464") if garden else cap_tint, false, true)
	for side: int in [-1,1]:
		for i in 6:
			var section := road[1+i%5]
			var offset := (section.x+section.y)*0.5
			var radius := 1.55 + (section.y-section.x-2.3)*0.59 + 0.26*sin(i*3.6+side)
			var z := 6.4 - i*3.52 + side*offset*0.72
			var x := side*(5.40+radius) + offset*0.42
			var y := 0.06 + i*0.20 + side*offset*0.23
			if suspended:
				x *= 1.27
				y -= 1.86
			var at := Vector3(x,y,z)
			for tier in 3:
				var shelf := MeshInstance3D.new()
				var mesh := CylinderMesh.new()
				mesh.radial_segments = (8 if suspended else 19) + i%3
				mesh.top_radius = radius + [0.56,0.25,0.10][tier]
				mesh.bottom_radius = mesh.top_radius + (0.16 if tier!=0 or not suspended else -1.12)
				mesh.height = [2.6,0.34,0.19][tier]
				shelf.mesh = mesh
				shelf.material_override = [stone,rim,cap][tier]
				shelf.position = at - Vector3.UP*[1.82,0.35,0.095][tier]
				shelf.rotation.y = offset
				shelf.scale.z = (0.58 if suspended else 1.06) + absf(offset)*0.36
				parent.add_child(shelf)
			var size := 0.72 + radius*0.24
			# Small rubble and plants break up the ledges without hiding the banks.
			if garden:
				parent.add_child(HD2DEnvironment.build_3d_fern_or_tree(at+Vector3(-side*0.94,0,0.25),false,0.88))
			elif land in ["pool","deep","ice","sand","ash","lava"]:
				parent.add_child(HD2DEnvironment.build_pixel_rock_debris(at+Vector3(-side*0.74,0,0.48),side+i,1.65, dye))
			if garden and i%2==0:
				parent.add_child(HD2DEnvironment.build_hd2d_tree("cycad",at,size*0.92,i+side+2))
			else:
				var flora := Sprite3D.new()
				flora.texture = load(ART+"prop_"+str(kit[1+(i+int(side>0))%2])+".png")
				flora.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				flora.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
				flora.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
				var h := (2.84 if i>=2 else 1.64)*size
				flora.pixel_size = h/float(flora.texture.get_height())
				flora.position = at+Vector3.UP*h*0.49
				flora.flip_h = side<0
				flora.modulate = Color.WHITE.lerp(Color(SURFACES[land][2]),0.24)
				parent.add_child(flora)
			if not suspended:
				var foot := at + Vector3(-side*(radius+0.73), -y-0.38, 0.28)
				if land in ["grove","grass"]:
					foot.y = -0.18
					parent.add_child(HD2DEnvironment.build_3d_fern_or_tree(foot,false,1.25))
				else:
					parent.add_child(HD2DEnvironment.build_pixel_rock_debris(foot, i+side, 1.78, dye))


func _landmark(parent: Node3D, side: float, z: float, height: float, mats: Array) -> void:
	var edges := banks(z)
	var reach := absf(edges.x if side < 0 else edges.y)
	var x := side * maxf(2.75 if compact else 3.27,reach + 1.12)
	var at := Vector3(x, elevation(z)-0.15, z)
	for level in 3:
		var plinth := MeshInstance3D.new()
		var rock := CylinderMesh.new()
		rock.radial_segments = 6 if land in ["ice","grid","star","void"] else 9
		rock.top_radius = 1.07 - level*0.12
		rock.bottom_radius = rock.top_radius + 0.09
		rock.height = [1.55,0.09,0.16][level]
		plinth.mesh = rock
		plinth.material_override = mats[2-level]
		plinth.position = at + Vector3.UP * [-0.775,0.045,0.17][level]
		parent.add_child(plinth)
	if land in ["grass","grove","shore"]:
		parent.add_child(HD2DEnvironment.build_3d_fern_or_tree(at+Vector3(0,0.24,0.12),false,0.64))
	var sprite := Sprite3D.new()
	sprite.name = landmark
	sprite.texture = load(ART+"prop_"+landmark+".png")
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.pixel_size = minf(height / sprite.texture.get_height(),2.06 / sprite.texture.get_width())
	sprite.position = at + Vector3.UP*(0.23+sprite.pixel_size*sprite.texture.get_height()*0.5)
	sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.flip_h = side < 0
	parent.add_child(sprite)


func _rock(tint: Color, side: bool = false, shelf: bool = false) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/epoch_outcrop.gdshader")
	var climate := 0.0
	if land == "ice":
		climate = 1.0
	elif land in ["grass", "grove"]:
		climate = 2.0
	elif land in ["grid", "sky", "marble", "void", "star"]:
		climate = 3.0
	elif land == "lava":
		climate = 4.0
	mat.set_shader_parameter("district", climate)
	mat.set_shader_parameter("mineral", tint)
	mat.set_shader_parameter("veins", dye)
	mat.set_shader_parameter("glow", 0.05 if side else 0.13)
	mat.set_shader_parameter("seed", float(species.hash() % 531) * 0.12)
	mat.set_shader_parameter("strata", side)
	mat.set_shader_parameter("erode", shelf and climate != 3.0)
	return mat


# Keep obstacles away from the moving steps and from the central approach.
# Use a local seed so a visit cannot change encounter or loot rolls.
func _understory(parent: Node3D) -> void:
	var growth = preload("res://scripts/expedition/river_gardens.gd").new()
	growth.rng.seed = species.hash()
	growth.name = "FossilGrove"
	parent.add_child(growth)
	growth.begin()
	var shade := Color("749444").lerp(Color("207d51"),growth.rng.randf())
	for i in 375:
		var z: float = growth.rng.randf_range(-2.6,8.)
		var edge := banks(z)
		var side := 1. if i%2 else -1.
		var x: float = (edge.y if side>0. else edge.x)+side*growth.rng.randf_range(.19,3.5)
		var at := Vector3(x,-.19,z)
		var height := .18+.14*(1.+sin(2.*x+z*.86))
		growth.tuft(at,22,shade,.35,height)
		if i%7==0:growth.bloom(at,height+.064,i)
		if i%19==0:growth.crown(at,Vector3(.67,.62,.57),shade,160)
	growth.flush()


func build(parent: Node3D, stepping: Array, materialize := false) -> void:
	var palette: Array = SURFACES[land]
	var tint := Color(palette[2])
	var bank := Color(palette[3])
	var deck_mat: Material = _rock(tint.lerp(dye, 0.12))
	if land in ["shore", "wood", "roof"]:
		var wood := ShaderMaterial.new()
		wood.shader = preload("res://shaders/epoch_boardwalk.gdshader")
		wood.set_shader_parameter("timber", tint)
		deck_mat = wood
	var mats := [deck_mat, _mat("stone_ruin_bw2", dye, 0.19), _rock(tint.darkened(0.29), true)]
	if not compact and palette[1] != "":
		var floor_plane := PlaneMesh.new()
		floor_plane.size = Vector2(54,54)
		var floor_node := MeshInstance3D.new()
		floor_node.mesh = floor_plane
		floor_node.position.y = -0.76 if land not in ["grass","grove","wood"] else -0.19
		if palette[1]=="water_bw2":
			var water := ShaderMaterial.new()
			water.shader = preload("res://shaders/hd2d_water.gdshader")
			water.set_shader_parameter("deep_color",bank.darkened(0.48))
			water.set_shader_parameter("shallow_color",bank.lightened(0.14))
			water.set_shader_parameter("flow",Vector2(0.12,0.15) if land=="ice" else Vector2(0.31,-0.29))
			floor_node.material_override=water
		else:
			var bed := ShaderMaterial.new()
			bed.shader = preload("res://shaders/domain_bed.gdshader")
			bed.set_shader_parameter("mineral",bank)
			var beds := {"grove":0, "grass":0, "lava":1, "roof":3, "wood":4, "grid":5}
			bed.set_shader_parameter("kind",beds.get(land, 2))
			bed.set_shader_parameter("phase",float(species.hash()%193)*.08)
			floor_node.material_override=bed
			if land in ["grass","grove"]:_understory(parent)
		parent.add_child(floor_node)
	if not compact:
		dress_banks(parent)
	_span(parent,summit,false,mats)
	if compact or not materialize:
		_span(parent,road,true,mats)
	else:
		for i in range(1,road.size()):
			var deck := Node3D.new()
			var pair: Array[Vector3] = [road[i-1],road[i]]
			parent.add_child(deck)
			_span(deck,pair,true,mats)
			deck.visible = i<=3
			deck.position.y = 0.0 if deck.visible else -1.45
			stepping.append({"node":deck, "z":road[i-1].z, "target_y":0.0, "materialized":deck.visible})
	var sign_x := -1.0 if road[2].x+road[2].y > 0 else 1.0
	_landmark(parent,sign_x,road[2].z,1.20 if compact else 1.64,mats)
	_landmark(parent,-sign_x,road[4].z,1.54 if compact else 2.08,mats)


func battle_floor(parent: Node3D) -> void:
	var palette: Array = SURFACES[land]
	var group := Node3D.new()
	group.name = "BattleCrest_" + species
	parent.add_child(group)
	group.position = Vector3(0,0.014-rise,10.4)
	group.scale = Vector3(2.26,1,2)
	var mats := [_mat(palette[0],Color(palette[2]).darkened(0.48)),_mat("",dye.darkened(0.3),0.18),_mat("cliff_rock_bw2",Color(palette[3]).darkened(0.42))]
	_span(group,summit,false,mats,true)
