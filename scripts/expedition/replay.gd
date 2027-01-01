extends Control
signal ended
var bout:Dictionary
var elapsed=0.0
var index=0
var play=true
var font
var fighters={}
var bg

func run(host,record):
	bout=record
	if bout.moves.is_empty():return
	var layer=CanvasLayer.new()
	layer.layer=124
	layer.process_mode=Node.PROCESS_MODE_ALWAYS
	host.add_child(layer)
	layer.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	font=MesozoicUIStyle.get_pixel_font(ThemeDB.fallback_font)
	bg=load("res://assets/tiles/legendary_domains/bg_forest_of_focus.png")
	await ended
	layer.queue_free()

func _process(dt):
	if play:
		elapsed+=dt
		if elapsed>=1.58:
			if index+1>=bout.moves.size():play=false
			else:
				elapsed=0.
				index+=1
		queue_redraw()

func _input(e):
	if not e.is_pressed() or e.is_echo():return
	get_viewport().set_input_as_handled()
	if e.is_action_pressed("ui_cancel"):
		ended.emit()
		return
	if e.is_action_pressed("ui_accept") or (e is InputEventKey and e.keycode==KEY_E):
		if elapsed>=1.58:index=0;elapsed=0.
		play=not play
	var step=int(e.is_action_pressed("ui_right"))-int(e.is_action_pressed("ui_left"))
	if step:
		index=wrapi(index+step,0,bout.moves.size())
		elapsed=.74
		play=false
	queue_redraw()

func _draw():
	if not font:return
	var row=bout.moves[index]
	draw_texture_rect(bg,Rect2(0,0,384,240),false,Color(.61,.69,.8))
	var start=Vector2(91,136)
	var finish=Vector2(288,94)
	var phase=smoothstep(.08,.58,elapsed)
	var flash=sin(clampf((elapsed-.55)*6.,0,PI))
	for i in 2:
		var id=row[i]
		if not fighters.has(id):
			var image=Sprite2D.new()
			FusionSpriteBuilder.apply_creature_visual(image,{"species_id":id})
			fighters[id]=image.texture
			image.free()
		var tex=fighters[id]
		if not tex:continue
		var dims=tex.get_size()
		var scale_fit=82./maxf(dims.x,dims.y)
		var loc=start if i==0 else finish
		var active=bool(row[2])==(i==0)
		draw_circle(loc+Vector2(0,36),35,Color("101c2544"))
		var dx=sin(phase*PI)*16 if active else -flash*9
		loc.x+=dx if i==0 else -dx
		var sz=dims*scale_fit
		if i==0:sz.x*=-1
		draw_texture_rect(tex,Rect2(loc-sz.abs()/2,sz),false,Color.WHITE if active else Color.WHITE.lerp(Color("ffafa2"),flash))
	var line=finish-start
	var at=start+line*(phase if row[2] else 1.-phase)
	var tint=Color.from_string(row[5],Color("ffce83"))
	for i in 7:
		var p=at+Vector2(cos(i),sin(i))*flash*32.
		draw_circle(p,3+6*sin(phase*PI),Color(tint,.52 if phase<1 else flash))
	draw_rect(Rect2(0,0,384,29),Color("112134ee"))
	draw_rect(Rect2(0,185,384,55),Color("112134fa"))
	draw_string(font,Vector2(14,19),"%s    %d / %d    %s"%[bout.label,index+1,bout.moves.size(),bout.result],HORIZONTAL_ALIGNMENT_LEFT,356,11,Color("ffda8d"))
	draw_string(font,Vector2(14,205),"%s   •   %s         %d HP"%["Partner" if row[2] else "Opponent",row[3],row[4]],HORIZONTAL_ALIGNMENT_LEFT,356,12,Color.WHITE)
	draw_string(font,Vector2(14,226),"E   Play / pause      ← →   Step      Esc   Return",HORIZONTAL_ALIGNMENT_LEFT,356,10,Color("8ae9cc"))
