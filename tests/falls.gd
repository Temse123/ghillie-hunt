extends SceneTree
# Drops bodies in every stance, on flat ground, slopes, in water and in mid-air.
# Measures how far they travel. Options after --: --look --out=folder --crowd
var Body=load("res://scripts/movement/avatar.gd")
var g
var bad:=0
func _initialize()->void:run.call_deferred()
func arg(id:String,other:String)->String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"+id+"="):return a.get_slice("=",1)
	return other
func frames(n:int)->void:
	for i in n:await physics_frame
func slope(x:float,z:float)->float:
	return Vector2(g.field.floor_at(x+.6,z)-g.field.floor_at(x-.6,z),g.field.floor_at(x,z+.6)-g.field.floor_at(x,z-.6)).length()/1.2
func clear_of(x:float,z:float)->bool:
	var q:=PhysicsShapeQueryParameters3D.new()
	var ball:=SphereShape3D.new();ball.radius=2.;q.shape=ball;q.collision_mask=1
	q.transform.origin=Vector3(x,g.field.floor_at(x,z)+2.6,z)
	return g.cam.get_world_3d().direct_space_state.intersect_shape(q,1).is_empty()
func ground(kind:String)->Vector3:
	var rng:=RandomNumberGenerator.new();rng.seed=9
	for i in 30000:
		var a:=Vector2(rng.randf_range(-90,90),rng.randf_range(-90,90))
		var wet:float=g.field.water_distance(a.x,a.y)
		if kind=="water" and wet>-.3 or kind!="water" and wet<3.:continue
		var s:=slope(a.x,a.y)
		if kind=="flat" and s>.05 or kind=="slope" and (s<.38 or s>.6):continue
		if !clear_of(a.x,a.y):continue
		return Vector3(a.x,g.field.floor_at(a.x,a.y),a.y)
	return Vector3.INF
func torso(sk):
	for sim in sk.get_children():
		if sim is PhysicalBoneSimulator3D:return sim.get_child(0)
	return null
func bones(sk)->Array:
	for sim in sk.get_children():
		if sim is PhysicalBoneSimulator3D:return sim.get_children()
	return []
func drop(at:Vector3,posture:float,velocity:Vector3,gun:int,height:float=1.1,lift:float=0.)->Skeleton3D:
	var b=Body.new();g.field.add_child(b)
	b.setup(11,gun,11);b.position=at+Vector3.UP*lift
	for i in 40:b.pose(.05,posture,velocity.length(),0,lift>0,false,true,0,velocity if velocity.length()>.1 else Vector3.FORWARD)
	var sk
	if Body.get_script_constant_map().has("WEIGHT"):
		sk=b.fall(g.field,velocity,20.)
		Body.strike(sk,b.position+Vector3(0,height*[1.,.68,.25][int(posture)],0),Vector3(3.8,0,0),gun)
	else:sk=b.fall(g.field,Vector3(3.8,0,0),20.)
	b.queue_free()
	return sk
func run()->void:
	g=load("res://scenes/range.tscn").instantiate();g.probing=true;root.add_child(g)
	while !g.menu or g.menu.screen!="home":await process_frame
	await g.open_field()
	var flat:=ground("flat");var hill:=ground("slope");var pool:=ground("water")
	var looking:=OS.get_cmdline_user_args().has("--look")
	if arg("tag",""):print("TAG ",arg("tag",""))
	if looking:
		g.menu.open_loadout();g.menu.panel("");g.set_process(false);g.hud.hide();g.studio.hide()
		g.field.plants.grass.set_shader_parameter("preview",false)
	if OS.get_cmdline_user_args().has("--crowd"):await crowd(flat);return
	var list:=[["standing",flat,0.,Vector3.ZERO,0,0.,1.05],["heavy rifle",flat,0.,Vector3.ZERO,2,0.,1.05],["head",flat,0.,Vector3.ZERO,1,0.,1.6],["legs",flat,0.,Vector3.ZERO,1,0.,.4],["crouched",flat,1.,Vector3.ZERO,0,0.,.8],["prone",flat,2.,Vector3.ZERO,0,0.,.8],["running",flat,0.,Vector3(0,0,-6.),0,0.,1.05],["jumping",flat,0.,Vector3(0,2.,-5.),0,.8,1.05],["slope",hill,0.,Vector3.ZERO,0,0.,1.05],["water",pool,0.,Vector3.ZERO,0,0.,1.05]]
	if arg("only",""):list=list.filter(func(v):return v[0] in arg("only","").split(","))
	for c in list:
		if !c[1].is_finite():print("FALL ",c[0]," no place");continue
		var sk=drop(c[1],c[2],c[3],c[4],c[6],c[5])
		var t=torso(sk)
		var start:Vector3=t.global_position
		var top:=start.y
		var down:=0
		var early:=0.
		if looking:
			var side:=Vector3(2.4,1.5,3.)
			g.cam.position=c[1]+side;g.cam.look_at(c[1]+Vector3.UP*.5);g.cam.fov=50
			g.field.plants.grass.set_shader_parameter("lane",2.2);g.field.plants.grass.set_shader_parameter("lane_a",c[1]+side);g.field.plants.grass.set_shader_parameter("lane_b",c[1])
			g.clock.update(11.,g.cam.position);g.field.atmosphere(g.cam.position,0,.1)
		for i in 300:
			await physics_frame
			top=maxf(top,t.global_position.y)
			var p:Vector3=t.global_position
			if down==0 and p.y-g.field.floor_at(p.x,p.z)<.42:down=i
			if i==150:early=Vector2(p.x-start.x,p.z-start.z).length()
			if looking and i in [6,18,30,45,70,150]:
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(arg("out",".")+"/"+c[0].replace(" ","-")+"-"+str([6,18,30,45,70,150].find(i))+".png")
		var end:Vector3=t.global_position
		var gone:=Vector2(end.x-start.x,end.z-start.z).length()
		var fastest:=0.
		var deep:=9.
		for b in bones(sk):
			fastest=maxf(fastest,b.linear_velocity.length())
			var p:Vector3=b.global_position
			deep=minf(deep,p.y-g.field.floor_at(p.x,p.z))
		print("FALL %-12s travel %.2f m  rise %.2f m  down after %.2f s  still moving %.2f m/s  slid %.2f m  lowest part %.2f m"%[c[0],gone,top-start.y,down/60.,fastest,absf(gone-early),deep])
		if c[0] in ["standing","heavy rifle","head","legs","crouched","prone"] and gone>1.:bad+=1;printerr("FAIL ",c[0]," travelled too far")
		if top-start.y>.08 and c[0]!="jumping":bad+=1;printerr("FAIL ",c[0]," rose")
		if deep<-.12:bad+=1;printerr("FAIL ",c[0]," sank")
		if fastest>.25:bad+=1;printerr("FAIL ",c[0]," did not settle")
		sk.queue_free();await frames(2)
	print("FALLS failed ",bad)
	g.sound.shutdown();await frames(3);g.quit_game()
func crowd(at:Vector3)->void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED);Engine.max_fps=0
	g.set_process(false);g.cam.position=at+Vector3(0,2.5,7);g.cam.look_at(at)
	for n in [0,8]:
		for i in n:drop(at+Vector3(i%4-1.5,0,i/4)*1.3,0.,Vector3.ZERO,0)
		await frames(5)
		var start:=Time.get_ticks_usec();var count:=0
		while Time.get_ticks_usec()-start<3000000:await process_frame;count+=1
		print("CROWD ",n," bodies, fps ",roundi(count/3.))
	g.sound.shutdown();await frames(3);g.quit_game()
