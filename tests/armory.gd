extends SceneTree
# Pictures of every rifle on a plain background. Needs a graphics device.
# -- --out=folder --list=gun:wrap:build:view,gun:wrap:build:view
# wrap -1 shows the bare rifle. Views: side, left, rear, front, top, action, muzzle, stock.
const Gun=preload("res://scripts/combat/rifle.gd")
const VIEWS={
	"side":[Vector3(1.9,.12,-.52),Vector3(0,-.10,-.52),52.],
	"left":[Vector3(-1.9,.12,-.52),Vector3(0,-.10,-.52),52.],
	"rear":[Vector3(.75,.42,.85),Vector3(0,-.10,-.30),48.],
	"front":[Vector3(.80,.20,-2.0),Vector3(0,-.10,-.75),44.],
	"top":[Vector3(.25,1.7,-.5),Vector3(0,-.10,-.5),52.],
	"action":[Vector3(.72,.16,-.16),Vector3(0,-.09,-.20),44.],
	"muzzle":[Vector3(.62,.10,-1.42),Vector3(0,-.09,-1.18),44.],
	"stock":[Vector3(.70,.06,.30),Vector3(0,-.15,.16),44.],
	"under":[Vector3(.55,-.75,-.80),Vector3(0,-.12,-.55),58.]}
func arg(id:String,fallback:String)->String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"+id+"="):return a.trim_prefix("--"+id+"=")
	return fallback
func _initialize()->void:run.call_deferred()
func run()->void:
	root.size=Vector2i(int(arg("wide","1100")),int(arg("wide","1100"))*62/150)
	root.msaa_3d=Viewport.MSAA_4X
	var world:=Node3D.new();root.add_child(world)
	var air:=WorldEnvironment.new();var e:=Environment.new();air.environment=e
	var sky:=Sky.new();var mat:=ProceduralSkyMaterial.new()
	mat.sky_top_color=Color("a9b6c2");mat.sky_horizon_color=Color("dfe0da");mat.ground_horizon_color=Color("8f8d84");mat.ground_bottom_color=Color("3d3b36")
	sky.sky_material=mat;e.sky=sky
	e.background_mode=Environment.BG_COLOR;e.background_color=Color("8b9094")
	e.ambient_light_source=Environment.AMBIENT_SOURCE_SKY;e.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	e.ambient_light_energy=.75;e.tonemap_mode=Environment.TONE_MAPPER_FILMIC;e.ssao_enabled=true;e.ssao_radius=.08
	world.add_child(air)
	for v in [[Vector3(-48,50,0),"fff0dc",1.7,true],[Vector3(-20,-130,0),"d5e2f0",.8,false]]:
		var lamp:=DirectionalLight3D.new();lamp.rotation_degrees=v[0];lamp.light_color=Color(v[1]);lamp.light_energy=v[2]
		lamp.shadow_enabled=v[3];lamp.directional_shadow_max_distance=8.;lamp.shadow_bias=.02;lamp.shadow_normal_bias=.3
		world.add_child(lamp)
	var cam:=Camera3D.new();world.add_child(cam);cam.near=.01;cam.current=true
	var gun:=Gun.new();world.add_child(gun)
	var out:=arg("out","res://builds")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	for item in arg("list","0:-1:0:side,1:-1:0:side,2:-1:0:side").split(","):
		var q:=item.split(":")
		var wrap:=int(q[1])
		var t:=Time.get_ticks_usec()
		gun.setup(int(q[0]),250 if wrap<0 else wrap,-1,-1,int(q[2]))
		var count:=0
		for k in gun.barrel.mesh.get_surface_count():count+=gun.barrel.mesh.surface_get_array_len(k)
		print(item,"  built in ",(Time.get_ticks_usec()-t)/1000," ms, ",count," points")
		gun.planted=1. if q.size()>4 else 0.
		gun.animate(0.,0.)
		var v:Array=VIEWS[q[3]]
		cam.fov=v[2]*.5
		cam.position=v[1]+(v[0]-v[1])*(2. if q[3] in ["side","left","top"] else 1.25)
		cam.fov=v[2]*(.5 if q[3] in ["side","left","top"] else .8)*.62
		cam.look_at(v[1],Vector3.UP)
		for i in 3:await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out+"/"+item.replace(":","_").replace("-","n")+".png")
	print("ARMORY done")
	quit()
