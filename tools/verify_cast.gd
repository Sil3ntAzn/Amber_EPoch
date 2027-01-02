extends Node
const Cast=preload("res://scripts/expedition/cast.gd")
var issues=0
var checked=0
var scene_count=0
var npc_looks={}
var examples=[]
var previous={}
var board=Image.create(960,960,false,Image.FORMAT_RGBA8)
var buildings={}
func _ready():
 process_mode=Node.PROCESS_MODE_ALWAYS
 call_deferred("capture")

func wait(n):
 for f in n: await get_tree().process_frame

func inspect(s,id):
 var seen={}
 scene_count+=1
 for obj in s.find_children("*","Node",true,false):
  var tex
  if obj is HD2DSpriteBillboard:
   if not obj.is_sheet_mode or not obj.is_visible_in_tree():continue
   tex=obj.sprite.texture
  elif obj is Sprite3D and obj.hframes==4 and (obj.get_parent()==s or s is StadiumSpectatorManager):
   tex=obj.texture
  else:continue
  if not tex:
   print("FAIL missing ",id," ",obj.name)
   issues+=1
   continue
  var pixels=tex.get_image()
  if pixels.is_compressed():pixels.decompress()
  pixels.convert(Image.FORMAT_RGBA8)
  var front=pixels.get_region(Rect2i(0,0,pixels.get_width()/4,pixels.get_height()/(1 if s is StadiumSpectatorManager else 4)))
  var fingerprint=hash(front.get_data())
  var key=Cast.identities.get(fingerprint,tex.resource_path.get_file())
  var who=str(id)+"/"+str(obj.name)+" "+key
  if seen.has(fingerprint):
   print("FAIL twins ",who," = ",seen[fingerprint])
   issues+=1
  seen[fingerprint]=who
  checked+=1
  if not str(key).begins_with("player_"):npc_looks[key]=true
  if previous.has(fingerprint):
   var recurring=key in ["professor_walk.png","rival_vex_walk.png","mom_walk.png","aurelius_walk.png"] or key.begins_with("player_") or key.begins_with("epoch_council_chamber:") or key.begins_with("cast:")
   if not recurring:
    print("FAIL reused ",who," = ",previous[fingerprint])
    issues+=1
   elif not str(key).begins_with("player_"):print("RETURN ",who," = ",previous[fingerprint])
  else:
   previous[fingerprint]=who
   if not ("Player" in str(obj.name)) and examples.size()<144:
    front.resize(80,80,Image.INTERPOLATE_NEAREST)
    board.blit_rect(front,Rect2i(0,0,80,80),Vector2i(examples.size()%12,examples.size()/12)*80)
    examples.append(key)
 print("CHECK ",id," ",seen.size())

func dispose(s):
 s.queue_free()
 await wait(3)
 get_tree().paused=false

func room(cat,id,sc,home="",trial=""):
 if not FileAccess.file_exists(sc):print("NO ROOM ",id," ",sc);return
 GameState.clear_last_building_exit()
 if home!="":GameState.set_last_building_exit(home,Vector2(220,210),Vector2.DOWN,id,false)
 GameState.current_gym_trial_id=trial
 GameState.active_trial_id=trial
 var s=load(sc).instantiate()
 if trial!="" and "trial_id" in s:s.trial_id=trial
 add_child(s)
 await wait(3)
 inspect(s,id)
 await dispose(s)

func check_bellwick_portraits():
 var strip=Image.create(288,96,false,Image.FORMAT_RGBA8)
 var portraits=[]
 for key in ["bellwick_archive","bellwick_shop","bellwick_loft"]:
  var profile=BuildingInterior.RESIDENCE_PROFILES[key]
  var npc=DynamicLoreNPC.new()
  npc.npc_id=profile.resident_id
  npc.npc_name=profile.resident_name
  npc.character_role_hint=profile.character_role
  npc.prop_style="npc"
  var tex=npc._resolve_story_or_archetype_portrait(npc.npc_name)
  npc.free()
  if not tex:
   issues+=1
   print("FAIL no portrait for ",key)
   continue
  var frame=tex.get_image()
  if frame.is_compressed():frame.decompress()
  frame.convert(Image.FORMAT_RGBA8)
  frame.resize(96,96,Image.INTERPOLATE_NEAREST)
  if frame.get_data() in portraits:
   issues+=1
   print("FAIL shared portrait in Bellwick ",key)
  strip.blit_rect(frame,Rect2i(0,0,96,96),Vector2i(portraits.size()*96,0))
  portraits.append(frame.get_data())
 strip.save_png("res://.godot/bellwick_portraits.png")

func capture():
 check_bellwick_portraits()
 board.fill(Color("928b7e"))
 GameState.reset_for_new_game(false)
 GameState.set_flag("starter_chosen",true,false)
 GameState.party=[GameState.create_creature("cycylo",18)]
 GameState.trainer_name="Wren"
 for t in GameState.APEX_TRIALS:GameState.cleared_apex_trials.append(t.trial_id)
 GameState.set_flag("epoch_citadel_unlocked",true,false)
 TimeOfDayManager.is_paused=true
 TimeOfDayManager.set_world_time(11.5,true)
 WeatherManager.set_weather("clear",true)
 for file in DirAccess.get_files_at("res://scenes/overworld"):
  if not file.ends_with(".tscn") or file=="CanonLegendaryDomain.tscn":continue
  var sc="res://scenes/overworld/"+file
  var s=load(sc).instantiate()
  add_child(s)
  await wait(4)
  var id=file.get_basename()
  inspect(s,id)
  if s is OverworldZone2D:
   for b in s.find_children("*","StaticBody2D",true,false):
    if b is OverworldBuilding and b.interior_scene_path!="":
     var bid=str(b.building_id)
     if bid=="":bid=str(b.name)
     buildings[bid]=[sc,b.interior_scene_path]
  await dispose(s)
 for t in GameState.APEX_TRIALS:
  var sc="res://overworld/interiors/"+("apex_trial_1" if t.trial_id=="trial_01_taro" else "trial_arena_interior")+".tscn"
  await room("Gyms",t.trial_id,sc,"",t.trial_id)
 for id in GameState.HIDDEN_GROTTO_TABLES:
  GameState.active_grotto_id=id
  await room("Grottos",id,"res://overworld/hidden_grotto_interior.tscn")
 var handled={}
 for id in buildings:
  var sc=buildings[id][1]
  if "trial_" in sc or "arena_battle" in sc:continue
  if "/interiors/" in sc and ("residence_" in sc or "tech_mart" in sc or "med_bay" in sc or "battle_dojo" in sc):
   await room("Homes" if "residence_" in sc else "Shops",id,sc,buildings[id][0])
   handled[sc]=true
  elif sc not in handled:
   await room("Buildings",id,sc,buildings[id][0])
   handled[sc]=true
 for id in BuildingInterior.RESIDENCE_PROFILES:
  if not buildings.has(id):
   await room("Homes",id,"res://overworld/interiors/residence_workshop_interior.tscn","res://scenes/overworld/fernhollow.tscn")
 for folder in ["overworld/interiors","scenes/interiors","scenes/interior","overworld/chambers","scenes/pois","scenes/landmarks","overworld/sanctuaries"]:
  for file in DirAccess.get_files_at("res://"+folder):
   if not file.ends_with(".tscn") or file in ["TrophyPlaqueProp.tscn","trial_arena_interior.tscn","apex_trial_1.tscn"]: continue
   var sc="res://"+folder+"/"+file
   if sc not in handled:await room("Local" if folder=="overworld/interiors" else folder.get_file().capitalize(),file.get_basename(),sc)
 for id in ["amber_arcade_interior","amber_preserve_dome","amber_preserve_lobby","apex_observatory","epoch_citadel_hub","epoch_council_chamber","fossil_nursery_interior","valencius_lab_interior"]:
  var sc="res://overworld/"+id+".tscn"
  if sc not in handled:await room("Buildings",id,sc)
 var journey=preload("res://scripts/expedition/journey.gd")
 journey.put("companion",true)
 journey.put("build5",true)
 for id in journey.SITES:
  for step in ([0,3,5] if id in ["prints","treaty"] else ([0,1,2,3] if id=="ranch" else [0])):
   if id=="ranch":journey.put("guest",step)
   else:journey.put(id,step)
   var land=preload("res://scripts/expedition/landscape.gd").new()
   add_child(land)
   land.build(id)
   inspect(land,id+str(step))
   await dispose(land)
 for theme in ["triassic_stadium","storm_glass_deck","epoch_observatory"]:
  var fans=StadiumSpectatorManager.new()
  add_child(fans)
  var before=checked
  fans.build_crowd(theme)
  inspect(fans,theme)
  if checked==before or checked-before!=fans.get_npc_spectator_count():
   print("FAIL crowd count ",theme)
   issues+=1
  fans.trigger_cheer()
  await dispose(fans)
 board.save_png("res://.godot/cast.png")
 print("RESULT ",scene_count," scenes / ",npc_looks.size()," distinct NPC looks / ",checked," visible character appearances / ",previous.size()," unique looks / ",Cast.sheets.size()," custom sheets / ",issues," failures")
 get_tree().quit(issues)
