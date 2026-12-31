extends SceneTree
# Look at the river, pond and falls from standing and prone, at set hours and in
# rain. Options after --: --out=dir --tag=name --hours=6.6,12 --rain
# --map=1 --size=2 --only=bank,falls --time (GPU cost with the water shown and hidden)
var g
func _initialize()->void:run.call_deferred()
func arg(id:String,other:String)->String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"+id+"="):return a.get_slice("=",1)
	return other
func frames(n:int)->void:
	for i in n:await process_frame
func run()->void:
	g=load("res://scenes/range.tscn").instantiate()
	root.add_child(g)
	while !g.menu or g.menu.screen!="home":await process_frame
	await g.open_field()
	var r:Dictionary=g.R.DEFAULT.merged({"warmup":false},true)
	r.map=int(arg("map","3"));r.size=int(arg("size","0"))
	if r.map!=g.field.map or g.R.radius(r)!=g.field.radius:await g.build_land(r,true)
	root.borderless=true;root.size=Vector2i(2560,1440)
	root.position=DisplayServer.screen_get_position(root.current_screen)
	g.cfg.preset(int(arg("preset","2")));g.cfg.values.cap=0;g.apply_settings()
	var wet:=OS.get_cmdline_user_args().has("--rain")
	if wet:g.clock.settings(g.cfg.values,2)
	g.menu.panel("");g.menu.hide();g.hud.hide();g.set_process(false);g.studio.hide()
	g.cam.keep_aspect=Camera3D.KEEP_WIDTH
	Engine.max_fps=0
	var f=g.field
	var fall:Vector4=f.falls[1]
	var mouth:Vector4=f.falls[4]
	var at:=func(x:float,z:float,up:float):return Vector3(x,maxf(f.floor_at(x,z),f.shore(x,z).y if f.water_distance(x,z)<0. else -99.)+up,z)
	var front:=func(q:Vector4,d:float,side:float,up:float):
		var dir:=-Vector2(q.x,q.y).normalized()
		var p:=Vector2(q.x,q.y)+dir*d+dir.orthogonal()*side
		return at.call(p.x,p.y,up)
	var views:={
		"bank":[at.call(f.stream_x(56.)+1.9,56.,1.65),Vector3(f.stream_x(66.),f.pond_y-.2,66.),90.],
		"down":[at.call(f.stream_x(60.)+.9,60.,1.65),Vector3(f.stream_x(62.5)-.2,f.pond_y-.4,62.5),80.],
		"prone":[at.call(f.stream_x(70.)-1.3,70.,.36),Vector3(f.stream_x(80.),f.pond_y,80.),85.],
		"pond":[at.call(f.pond.x+7.6,f.pond.y-3.,1.65),Vector3(f.pond.x-3.,f.pond_y-.3,f.pond.y+2.),90.],
		"falls":[front.call(fall,8.5,1.5,1.65),Vector3(fall.x,fall.w+4.6,fall.y),90.],
		"base":[front.call(fall,3.6,1.,1.5),Vector3(fall.x,fall.w+.6,fall.y),85.],
		"fallprone":[front.call(fall,5.2,-1.2,.4),Vector3(fall.x,fall.w+2.4,fall.y),90.],
		"mouth":[at.call(f.stream_x(f.radius-16.),f.radius-16.,1.65),Vector3(mouth.x,mouth.w+3.,mouth.y),80.]}
	var rid:=root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid,true)
	var pick:PackedStringArray=arg("only",",".join(views.keys())).split(",")
	for hour in arg("hours","9").split(","):
		for id in pick:
			var v:Array=views[id]
			g.cam.position=v[0];g.cam.look_at(v[1],Vector3.UP);g.cam.fov=v[2]
			g.clock.update(float(hour),v[0])
			for i in 26:
				f.atmosphere(v[0]-Vector3.UP*1.6,g.clock.weather,.016)
				await process_frame
			if arg("out","")!="":
				await RenderingServer.frame_post_draw
				var img:=root.get_texture().get_image()
				img.save_png("%s/%s-%s-%s%s.png"%[arg("out",""),arg("tag","w"),id,hour,"-rain" if wet else ""])
			if OS.get_cmdline_user_args().has("--time"):
				var every:Array=f.get_tree().get_nodes_in_group("water")
				var sets:={"all":every,"mist":every.filter(func(o):return o is GPUParticles3D),"surface":every.filter(func(o):return o is MeshInstance3D and o.mesh.surface_get_material(0)==f.water),"falls":every.filter(func(o):return o is MeshInstance3D and o.mesh.surface_get_material(0)==f.rim.torrent)}
				for kind in sets:
					var parts:Array=sets[kind]
					var cost:=[]
					for shown in [true,false,true,false]:
						for o in parts:o.visible=shown
						await frames(14)
						var gpu:=[]
						for i in 60:
							await process_frame
							gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
						gpu.sort();cost.append(gpu[30])
					for o in parts:o.visible=true
					print("WATER %-10s %-8s with %.2f ms  without %.2f ms  cost %.2f ms"%[id,kind,(cost[0]+cost[2])*.5,(cost[1]+cost[3])*.5,(cost[0]+cost[2]-cost[1]-cost[3])*.5])
	print("WATER VIEWS DONE")
	g.quit_game()
