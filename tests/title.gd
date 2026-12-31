extends SceneTree
# Takes the picture behind the main menu: an empty field at first light, until
# you notice the hunter in it. Needs a window, not --headless, and
# --fixed-fps 60, because nothing is drawn until the shot is set.
# Options after --: --out=file.webp --wide=3840 --spot=x,z --side=degrees
# --hour=6.6 --suit=3 --far=5 --up=.5 --fov=46 --aim=.2 --season=0 --quality=.8
const Body=preload("res://scripts/movement/avatar.gd")
var g
func _initialize()->void:run.call_deferred()
func arg(id:String,other:String)->String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"+id+"="):return a.get_slice("=",1)
	return other
func num(id:String,other:float)->float:return float(arg(id,str(other)))
# Places beside a path with bare ground under the camera and an open field behind.
func search(f,count:int)->Array:
	var sun:Vector3=g.clock.sun.global_basis.z
	var way:=Vector2(sun.x,sun.z).normalized().rotated(-deg_to_rad(num("side",28.)))
	var right:=Vector2(-way.y,way.x)
	var dice:=RandomNumberGenerator.new();dice.seed=int(arg("seed","1"))
	var found:=[]
	for i in 60000:
		var at:=Vector2(dice.randf_range(-105,105),dice.randf_range(-105,105))
		if f.beyond(at.x,at.y)>-14. or f.near_hut(at,12.) or f.water_distance(at.x,at.y)<5.:continue
		var beside:float=f.trail(at.x,at.y)
		if beside<1.3 or beside>2.6:continue
		var eye:=at-way*num("far",5.)-right*num("shift",1.3)
		if f.trail(eye.x,eye.y)>.7 or f.trail(eye.x+way.x*1.6,eye.y+way.y*1.6)>1.1:continue
		var ground:float=f.height(at.x,at.y)
		if absf(ground-f.height(eye.x,eye.y))>.5:continue
		var open:=true
		for d in [7.,12.,18.,26.,36.]:
			var p:Vector2=at+way*d
			if f.woods(p)>.2 or f.near_hut(p,4.) or f.height(p.x,p.y)>ground+1.2:open=false;break
		if !open or found.any(func(o):return o.distance_to(at)<12.):continue
		found.append(at)
		if found.size()>=count:break
	return found.map(func(p):return "%.1f,%.1f"%[p.x,p.y])
func run()->void:
	RenderingServer.render_loop_enabled=false
	g=load("res://scenes/range.tscn").instantiate()
	root.add_child(g);g.set_process_input(false)
	while !g.menu or g.menu.screen!="home":await process_frame
	await g.open_field(g.R.DEFAULT.merged({"season":int(arg("season","0"))},true))
	var wide:=int(arg("wide","1280"))
	root.borderless=true;root.size=Vector2i(wide,wide*9/16)
	g.cfg.preset(3);g.cfg.values.cap=0;g.cfg.values.grain=0.;g.apply_settings()
	g.menu.panel("");g.menu.hide();g.hud.hide();g.set_process(false);g.studio.hide()
	root.disable_3d=false;g.field.show();g.field.plants.grass.set_shader_parameter("preview",false)
	var f=g.field
	g.clock.settings(g.cfg.values,int(arg("weather","1")))
	g.cam.keep_aspect=Camera3D.KEEP_WIDTH;g.cam.weapon.hide()
	g.clock.update(num("hour",6.6),Vector3.ZERO)
	var spots:=arg("spot","18,14").split(";")
	if arg("find","")!="":spots=PackedStringArray(search(f,int(arg("find","6"))))
	for spot in spots:
		var at:=Vector2(float(spot.get_slice(",",0)),float(spot.get_slice(",",1)))
		var feet:=Vector3(at.x,f.floor_at(at.x,at.y),at.y)
		g.clock.update(num("hour",6.6),feet)
		var sun:Vector3=g.clock.sun.global_basis.z
		# Camera low in the grass, looking past the hunter toward the light.
		var way:=Vector3(sun.x,0,sun.z).normalized().rotated(Vector3.UP,deg_to_rad(num("side",28.)))
		var right:=way.cross(Vector3.UP)
		var eye:=feet-way*num("far",5.)-right*num("shift",1.3)
		eye.y=f.floor_at(eye.x,eye.z)+num("up",.55)
		var model=Body.new();f.add_child(model)
		model.setup(int(arg("suit","3")),int(arg("gun","0")),int(arg("suit","3")))
		model.position=feet
		# Rifle toward the left of the picture and a little to the viewer.
		var face:=(-right-way*num("aim",.35)).normalized()
		model.rotation.y=atan2(-face.x,-face.z)
		for i in 60:model.pose(.05,2.,0.,.04,false,false,true,0.)
		g.cam.fov=num("fov",46.);g.cam.position=eye
		g.cam.look_at(eye+way*10.+Vector3.UP*num("tilt",.35),Vector3.UP)
		g.cam.lens.exposure_multiplier=num("light",1.)
		g.cam.lens.dof_blur_far_enabled=true;g.cam.lens.dof_blur_far_distance=num("far",5.)+9.;g.cam.lens.dof_blur_far_transition=40.
		for i in 20:await process_frame
		RenderingServer.render_loop_enabled=true
		for i in 6:
			f.atmosphere(eye,g.clock.weather,.016)
			await process_frame
		await RenderingServer.frame_post_draw
		var img:=root.get_texture().get_image()
		var to:=arg("out","/tmp/title.webp").replace("#",spot.replace(",","_"))
		assert(img.save_webp(to,true,num("quality",.8))==OK)
		print("SAVED ",to," ",img.get_size()," sun ",sun," water ",f.water_distance(at.x,at.y)," hut ",f.near_hut(at,6.))
		RenderingServer.render_loop_enabled=false
		model.queue_free()
	quit()
