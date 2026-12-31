extends SceneTree
# Take the picture and the layout that the Maps tab shows for one map. Needs a
# window, not --headless. Import the project again afterwards.
# Options after --: --map=N (from 0) --out=folder (resources/maps when left out)
# --layout redraws the layout alone.
# --spot="x,z,up,x,z,up,view,hour;…" saves trial pictures from those spots only.
const Plan=preload("res://scripts/ui/radar.gd")
# One line for each map: where the camera stands and what it looks at, both as
# x, z and height over the ground, then the width of view and the hour.
const SPOTS=[
	[106.,-37.,1.7,118.,-43.,5.,85.,9.],
	[-24.,5.,1.7,-40.,8.,1.5,75.,9.],
	[4.,28.,3.2,-12.,46.,0.,80.,16.],
	[18.,14.,6.,110.,4.,9.,75.,8.5]]
const SETUP="[remap]\n\nimporter=\"texture\"\ntype=\"CompressedTexture2D\"\n\n[params]\n\ncompress/mode=1\ncompress/lossy_quality=0.6\nmipmaps/generate=true\n"
var g
func _initialize()->void:run.call_deferred()
func arg(id:String,other:String)->String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"+id+"="):return a.get_slice("=",1)
	return other
func store(img:Image,path:String,quality:float)->void:
	assert(img.save_webp(path,true,quality)==OK)
	# Small cards need mipmaps, which a picture does not get by default.
	if path.begins_with("res://") and !FileAccess.file_exists(path+".import"):FileAccess.open(path+".import",FileAccess.WRITE).store_string(SETUP)
	print("SAVED ",path," ",img.get_size()," ",FileAccess.get_file_as_bytes(path).size()/1024," KB")
func shoot(v:Array)->Image:
	var f=g.field
	var eye:=Vector3(v[0],f.floor_at(v[0],v[1])+v[2],v[1])
	g.cam.position=eye;g.cam.fov=v[6]
	g.cam.look_at(Vector3(v[3],f.floor_at(v[3],v[4])+v[5],v[4]),Vector3.UP)
	g.clock.update(v[7],eye)
	g.cam.lens.exposure_multiplier=1.+g.clock.daylight*(f.overhead(eye,g.clock.sun.global_basis.z)*.26-.034)
	for i in 40:
		f.atmosphere(Vector3(0,-100,0),0,.016)
		await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()
func run()->void:
	g=load("res://scenes/range.tscn").instantiate()
	root.add_child(g)
	g.set_process_input(false)
	while !g.menu or g.menu.screen!="home":await process_frame
	var map:=int(arg("map","0"))
	var out:=arg("out","res://resources/maps")
	# --season=1 takes the pictures of the snow map.
	var season:=int(arg("season","0"))
	var tail:="-snow" if season else ""
	if map!=g.field.map or season:await g.build_land(g.R.DEFAULT.merged({"map":map,"season":season},true),true)
	root.borderless=true;root.size=Vector2i(1600,900)
	root.position=DisplayServer.screen_get_position(root.current_screen)
	g.cfg.preset(3);g.cfg.values.cap=0;g.apply_settings()
	g.menu.panel("");g.menu.hide();g.hud.hide();g.set_process(false);g.studio.hide();g.keylight.hide()
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	g.field.plants.grass.set_shader_parameter("preview",false)
	g.cam.keep_aspect=Camera3D.KEEP_WIDTH
	var trial:=arg("spot","")
	if trial:
		var spots:=trial.split(";")
		for i in spots.size():store(await shoot(Array(spots[i].split_floats(","))),"%s/map%d-trial%d.webp"%[out,map+1,i],.5)
	else:
		if !OS.get_cmdline_user_args().has("--layout"):store(await shoot(SPOTS[map]),"%s/map%d%s.webp"%[out,map+1,tail],.35)
		store(Plan.plan(g.field,896,true),"%s/map%d%s-layout.webp"%[out,map+1,tail],.85)
	g.quit_game()
