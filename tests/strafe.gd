extends SceneTree
# A repeatable continuous strafe and turn through a nearby trunk's sightline.
# Run with -- --probe --saved-video to use the user's rendering options without saving them.
var g
var p
var elapsed:=0.
var yaw_start:=0.
var strafe_sign:=0.
var last_view:=0.
var last_aim:=0.
var peak:=0.
var misses:=0
var fraction_min:=1.
var fraction_max:=0.
var lateral:=0.
var dt_ms:Array[float]=[]
var last_pos:=Vector3.ZERO
var stamp:=0
var saved:=false
var frame_samples:=0
var facing_gap:=0.
var stalls:=0
var worst_step:=0.

func _initialize()->void:run.call_deferred()
func run()->void:
	if OS.get_cmdline_user_args().has("--1440p"):
		root.borderless=true
		root.size=Vector2i(2560,1440)
	g=load("res://scenes/range.tscn").instantiate()
	root.add_child(g)
	while !g.menu or g.menu.screen!="home":await process_frame
	saved=OS.get_cmdline_user_args().has("--saved-video")
	if saved:
		var prefs=preload("res://scripts/settings/preferences.gd").new()
		prefs.read()
		g.cfg.values=prefs.values.duplicate()
	g.cfg.values.view=1
	g.cfg.values.blur=0.
	g.apply_settings()
	g.session.port=31905
	assert(g.session.host("Strafe","",g.R.DEFAULT.merged({"warmup":false,"map":3},true),[0,0,0],false,true)==OK)
	g.session.start()
	while g.session.stage!="field":await process_frame
	p=g.session.me()
	var near_tree:=Vector2(100,100)
	for item in g.field.cover:
		var at:=Vector2(item.x,item.z)
		if item.y<3. and at.length()<near_tree.length():near_tree=at
	var foot:=near_tree.normalized()*(near_tree.length()-4.)
	p.deploy(Vector3(foot.x,g.field.floor_at(foot.x,foot.y)+.035,foot.y),g.session.rules)
	yaw_start=atan2(-near_tree.x,-near_tree.y)
	p.yaw=yaw_start
	g.cam.reset(p)
	g.cam.yaw=yaw_start
	for i in 75:await process_frame
	print("Settings ",root.size," AA ",g.cfg.values.aa," cap ",Engine.max_fps," screen ",DisplayServer.screen_get_size()," tree ",near_tree," player ",p.position)
	last_aim=g.cam.yaw;last_view=g.cam.rotation.y
	last_pos=p.visual
	stamp=Time.get_ticks_usec()
	while elapsed<7.:
		var seconds:=minf(.05,root.get_process_delta_time())
		elapsed+=seconds
		var direction:=signf(cos(elapsed*4.4))
		if direction!=strafe_sign:
			Input.action_release("left");Input.action_release("right")
			Input.action_press("right" if direction>0. else "left")
			strafe_sign=direction
		var desired:=yaw_start+sin(elapsed*3.2)*.47
		g.cam.turn(Vector2(angle_difference(desired,g.cam.yaw)/(.00216*g.cfg.values.sensitivity),0))
		await process_frame
		var now:=Time.get_ticks_usec()
		dt_ms.append((now-stamp)*.001)
		stamp=now
		var frac:=Engine.get_physics_interpolation_fraction()
		fraction_min=minf(fraction_min,frac);fraction_max=maxf(fraction_max,frac)
		var yaw:float=g.cam.rotation.y
		var error:=absf(rad_to_deg(angle_difference(last_view,yaw)-angle_difference(last_aim,g.cam.yaw)))
		peak=maxf(error,peak)
		facing_gap=maxf(facing_gap,absf(rad_to_deg(angle_difference(p.mesh_body.rotation.y,yaw))))
		if error>.1:misses+=1
		var gap:=last_pos.distance_to(p.visual)
		if gap<.000001 and p.velocity.length()>2.0:stalls+=1
		lateral+=gap
		worst_step=maxf(worst_step,gap)
		frame_samples+=1
		last_pos=p.visual;last_aim=g.cam.yaw;last_view=yaw
	Input.action_release("left");Input.action_release("right")
	dt_ms.sort()
	print("STRAFE frames ",frame_samples," peak uncommanded turn deg ",peak," over .1 deg ",misses," motion stalls ",stalls," distance ",lateral," longest step ",worst_step," frac ",fraction_min," to ",fraction_max," FPS ",1000.*dt_ms.size()/dt_ms.reduce(func(a,b):return a+b,0.)," ms p50 ",dt_ms[dt_ms.size()/2]," p95 ",dt_ms[int(dt_ms.size()*.95)]," p99 ",dt_ms[int(dt_ms.size()*.99)])
	print("Max model-to-camera yaw error ",facing_gap," deg")
	g.session.leave()
	if peak>.001 or facing_gap>.001 or lateral<15. or frame_samples<10:
		printerr("FAIL strafe alignment")
		quit(1);return
	g.quit_game()
