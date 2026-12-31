extends SceneTree
# Fixed viewpoints at native 1440p. Switches one feature off at a time, so the
# difference from "all" is what that feature costs. Options after --:
# --only=all,shadow   --frames=90   --preset=2   --hour=9
var g
var views:=[]
var suits:=[]
func _initialize()->void:run.call_deferred()
func arg(id:String,other:String)->String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"+id+"="):return a.get_slice("=",1)
	return other
func frames(n:int)->void:
	for i in n:await process_frame
func aim(v:Array)->void:
	g.cam.position=v[1];g.cam.look_at(v[2],Vector3.UP);g.cam.fov=v[3]
	g.clock.update(float(arg("hour","9")),v[1])
	g.field.atmosphere(v[1]-Vector3.UP*1.6,g.clock.weather,0.)
func spot(x:float,z:float,up:float)->Vector3:return Vector3(x,g.field.floor_at(x,z)+up,z)
var spikes:=0
var samples:=0
var wasfar:=0.
var rings:=false
var copies:={}
var casters:=[]
var regroup:=[]
var split_from:=[]
var beyond:=[]
func hide_range(eye:Vector3)->void:
	for o in beyond[0]:
		var a:AABB=o.global_transform*o.get_aabb()
		var d:=eye.distance_to(eye.clamp(a.position,a.end))
		o.visible=d<beyond[1] or d>=beyond[2]
func sort_rings(list:Array,mat,eye:Vector3)->void:
	if !copies.has(mat):
		copies[mat]=[]
		for i in 5:
			var m=mat.duplicate();m.render_priority=-10+i;copies[mat].append(m)
	for o in list:
		if o.multimesh.mesh.get_surface_count()>1:continue
		var a:AABB=o.global_transform*o.get_aabb()
		var d:=eye.distance_to(eye.clamp(a.position,a.end))
		o.material_override=copies[mat][0 if d<4. else 1 if d<14. else 2 if d<30. else 3 if d<60. else 4]
func low_shadows(f,on:bool)->void:
	if on:
		for c in casters:c[1].queue_free();c[0].cast_shadow=1
		casters.clear();return
	for o in f.vegetation:
		var m:ArrayMesh=o.multimesh.mesh
		if !m.has_meta("low"):
			var low:=ArrayMesh.new()
			for i in m.get_surface_count():
				var sd=RenderingServer.mesh_get_surface(m.get_rid(),i)
				var arr:=m.surface_get_arrays(i)
				if sd.has("lods") and sd.lods.size():
					var raw:PackedByteArray=sd.lods[-1].index_data
					var wide:bool=arr[Mesh.ARRAY_VERTEX].size()>65535
					var idx:=PackedInt32Array()
					for k in raw.size()/(4 if wide else 2):idx.append(raw.decode_u32(k*4) if wide else raw.decode_u16(k*2))
					print("  surface ",i," tris ",arr[Mesh.ARRAY_INDEX].size()/3," -> ",idx.size()/3)
					arr[Mesh.ARRAY_INDEX]=idx
				low.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr);low.surface_set_material(i,m.surface_get_material(i))
			m.set_meta("low",low)
		var mm:MultiMesh=o.multimesh.duplicate();mm.mesh=m.get_meta("low")
		var c:=MultiMeshInstance3D.new();c.multimesh=mm;c.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		o.get_parent().add_child(c);o.cast_shadow=0;casters.append([o,c])
func by_material(mat)->Array:
	return g.field.find_children("*","GeometryInstance3D",true,false).filter(func(o):
		var m=o.multimesh.mesh if o is MultiMeshInstance3D else o.mesh if o is MeshInstance3D else null
		if !m or m.get_surface_count()==0:return false
		return range(m.get_surface_count()).any(func(i):return m.surface_get_material(i)==mat))
func run()->void:
	g=load("res://scenes/range.tscn").instantiate()
	root.add_child(g)
	while !g.menu or g.menu.screen!="home":await process_frame
	await g.open_field()
	root.borderless=true;root.size=Vector2i(2560,1440)
	root.position=DisplayServer.screen_get_position(root.current_screen)
	g.cfg.preset(int(arg("preset","2")));g.cfg.values.cap=0;g.apply_settings()
	g.menu.panel("");g.menu.hide();g.set_process(false);g.studio.hide()
	g.cam.keep_aspect=Camera3D.KEEP_WIDTH
	Engine.max_fps=0
	var f=g.field
	var fall=f.falls[0]
	var inward:=-Vector2(fall.x,fall.y).normalized()
	views=[
		["meadow",spot(30,-30,1.65),spot(-10,-10,1.2),90.],
		["woods",spot(20,70,1.65),spot(-30,90,1.6),90.],
		["prone",spot(-30,-20,.35),spot(0,-10,.8),90.],
		["scope",spot(0,-84,1.65),spot(20,30,1.),14.],
		["river",spot(f.stream_x(52.),52.,1.65),Vector3(f.stream_x(70.),f.pond_y,70.),90.],
		["falls",spot(fall.x+inward.x*13.,fall.y+inward.y*13.,1.65),Vector3(fall.x,fall.w+4.,fall.y),90.]]
	# A squad in different suits in front of the meadow camera.
	for i in 6:
		var b=g.Body.new();f.add_child(b)
		b.setup(i,i%3,i)
		var at:=Vector2(30,-30).lerp(Vector2(-10,-10),.08+.05*i)+Vector2(.45,.9)*(i%3-1)*2.2
		b.position=spot(at.x,at.y,0.);b.rotation.y=i;suits.append(b)
	await frames(60)
	var grass:=by_material(f.plants.grass)
	var trees:=by_material(f.plants.leaf)
	var ground:=by_material(f.land)
	var water:=by_material(f.water)
	var env=g.clock.env
	var sun=g.clock.sun
	var all={
		"all":[],
		"shadow":[func(on):sun.shadow_enabled=on],
		"treeshadow":[func(on):f.set_shadows(on)],
		"ssao":[func(on):env.ssao_enabled=on],
		"volfog":[func(on):env.volumetric_fog_enabled=on],
		"grass":[func(on):for o in grass:o.visible=on],
		"leaves":[func(on):for o in trees:o.visible=on],
		"ground":[func(on):for o in ground:o.visible=on],
		"water":[func(on):for o in water:o.visible=on],
		"suits":[func(on):for o in suits:o.visible=on],
		"fxaa":[func(on):root.screen_space_aa=1 if on else 0],
		"sky":[func(on):env.background_mode=Environment.BG_SKY if on else Environment.BG_COLOR],
		"hud":[func(on):g.hud.visible=on]}
	var swap:=func(mat,on,pairs):
		var sh=mat.shader
		if !mat.has_meta("was"):mat.set_meta("was",sh)
		if on:mat.shader=mat.get_meta("was");return
		var c:String=mat.get_meta("was").code
		for q in pairs:
			assert(c.contains(q[0]));c=c.replace(q[0],q[1])
		var n2:=Shader.new();n2.code=c
		var keep:={}
		for u in sh.get_shader_uniform_list():keep[u.name]=mat.get_shader_parameter(u.name)
		mat.shader=n2
		for k in keep:mat.set_shader_parameter(k,keep[k])
	var solids:=[f.plants.bark,f.plants.rock,f.rim.stone,load("res://scripts/world/forge.gd").fabric()]
	var order:=func(on):
		for m in solids:m.render_priority=0 if on else -20
		f.land.render_priority=0 if on else 20
	all["order"]=[order]
	all["groundlast"]=[func(on):f.land.render_priority=0 if on else 20]
	all["order_far150"]=[order,func(on):g.cam.far=wasfar if on else 150.]
	all["far150"]=[func(on):g.cam.far=wasfar if on else 150.]
	var flat:=[["filter_linear_mipmap_anisotropic","filter_linear_mipmap"]]
	all["aniso"]=[func(on):swap.call(f.plants.leaf,on,flat);swap.call(f.plants.grass,on,flat)]
	all["nonormal"]=[func(on):swap.call(f.plants.leaf,on,[["if(detail>0.)","if(false)"]]);swap.call(f.plants.grass,on,[["if(detail>0.)","if(false)"]])]
	all["shadowlod"]=[func(on):low_shadows(f,on)]
	all["rings"]=[order,func(on):rings=!on;if on:for o in grass+trees:o.material_override=null]
	var cut:=func(list,on,lo,hi):
		beyond=[] if on else [list,lo,hi]
		if on:for o in list:o.visible=true
	all["half"]=[func(on):root.scaling_3d_scale=1. if on else .5]
	all["grass0-16"]=[func(on):cut.call(grass,on,0.,16.)]
	all["grass16-40"]=[func(on):cut.call(grass,on,16.,40.)]
	all["grass40-80"]=[func(on):cut.call(grass,on,40.,80.)]
	all["grass80+"]=[func(on):cut.call(grass,on,80.,2000.)]
	all["leaf0-16"]=[func(on):cut.call(trees,on,0.,16.)]
	all["leaf16-40"]=[func(on):cut.call(trees,on,16.,40.)]
	all["leaf40-80"]=[func(on):cut.call(trees,on,40.,80.)]
	all["leaf80+"]=[func(on):cut.call(trees,on,80.,2000.)]
	var far_trees:=trees.filter(func(o):return o is MultiMeshInstance3D and o.multimesh.mesh==f.plants.meshes[12])
	all["horizon"]=[func(on):for o in far_trees:o.visible=on]
	all["accents"]=[func(on):for o in grass:if o.multimesh.mesh!=f.plants.meshes[6]:o.visible=on]
	all["lod2"]=[func(on):root.mesh_lod_threshold=1. if on else 2.]
	all["nolod"]=[func(on):root.mesh_lod_threshold=1. if on else 0.]
	# Rebuild the tree groups on a finer grid: tighter culling and detail choice.
	var fine:=func(on,size):
		if on:
			for o in regroup:o.queue_free()
			for o in split_from:o.show()
			regroup.clear();split_from.clear();return
		for o in f.vegetation:
			var bins:={}
			for i in o.multimesh.instance_count:
				var t:Transform3D=o.multimesh.get_instance_transform(i)
				var key:=Vector2i(floori(t.origin.x/size),floori(t.origin.z/size))
				if !bins.has(key):bins[key]=[]
				bins[key].append(t)
			for k in bins:
				var n2=load("res://scripts/world/forge.gd").group(f.trees,o.multimesh.mesh,bins[k])
				n2.lod_bias=o.lod_bias;regroup.append(n2)
			o.hide();split_from.append(o)
		print("  groups ",split_from.size()," -> ",regroup.size())
	all["fine16"]=[func(on):fine.call(on,16.)]
	all["fine8"]=[func(on):fine.call(on,8.)]
	all["still_sky"]=[func(on):env.sky.process_mode=Sky.PROCESS_MODE_REALTIME if on else Sky.PROCESS_MODE_INCREMENTAL]
	all["blank"]=[func(on):root.disable_3d=!on]
	all["lod14"]=[func(on):root.mesh_lod_threshold=1. if on else 1.4]
	all["hardshadow"]=[func(on):RenderingServer.directional_soft_shadow_filter_set_quality(2 if on else 0)]
	all["noblend"]=[func(on):sun.directional_shadow_blend_splits=on]
	all["anisoleaf"]=[func(on):swap.call(f.plants.leaf,on,flat)]
	all["anisograss"]=[func(on):swap.call(f.plants.grass,on,flat)]
	all["aniso4"]=[func(on):root.anisotropic_filtering_level=3 if on else 2]
	all["aniso2"]=[func(on):root.anisotropic_filtering_level=3 if on else 1]
	all["base2"]=[];all["base3"]=[];all["base4"]=[]
	wasfar=g.cam.far;print("FAR ",wasfar)
	if arg("shots","")!="":
		# Still air, so two builds can be compared pixel by pixel.
		f.plants.wind=0.;f.rain_state=-1
		g.hud.hide()
		for v in views:
			aim(v)
			await frames(30)
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(arg("out",".")+"/"+arg("shots","")+"-"+v[0]+".png")
		g.cfg.apply_render(root,env,sun,f)
	var pick:PackedStringArray=arg("only",",".join(all.keys())).split(",")
	var n:=int(arg("frames","70"))
	var rid:=root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid,true)
	print("BENCH size ",root.size," preset ",g.cfg.values.preset," grass sets ",grass.size()," leaf sets ",trees.size())
	var base:={}
	for id in pick:
		for t in all[id]:t.call(false)
		var line:="%-11s"%id
		var sum:=0.
		for v in views:
			aim(v)
			if beyond.size():hide_range(v[1])
			if rings:sort_rings(grass,f.plants.grass,v[1]);
			await frames(22)
			var gpu:=[];var cpu:=0.;var ms:=[];var last:=Time.get_ticks_usec()
			for i in n:
				await process_frame
				var now:=Time.get_ticks_usec()
				ms.append((now-last)*.001);last=now
				gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
				cpu+=RenderingServer.viewport_get_measured_render_time_cpu(rid)
			gpu.sort();ms.sort()
			var m:float=gpu[n/2]
			spikes+=gpu.filter(func(x):return x>m+2.5).size();samples+=n
			sum+=m
			if id=="all":base[v[0]]=m
			line+=" | %s %.2f"%[v[0],m]
			if id=="all":line+=" (frame %.2f cpu %.2f draws %d Mtri %.2f)"%[ms[n/2],cpu/n,Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)/1e6]
			elif base.has(v[0]):line+=" (%+.2f)"%(m-base[v[0]])
		print(line," | mean %.2f | spikes %d of %d"%[sum/views.size(),spikes,samples]);spikes=0;samples=0
		for t in all[id]:t.call(true)
	g.quit_game()
