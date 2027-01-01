extends Node3D
const H=preload("res://scripts/movement/hunter.gd")
const R=preload("res://resources/rules.gd")
const K=preload("res://resources/kit.gd")
const Land=preload("res://scripts/world/valley.gd")
const Body=preload("res://scripts/movement/avatar.gd")
const Gun=preload("res://scripts/combat/rifle.gd")
const Marks=preload("res://scripts/world/markers.gd")
const Targets=preload("res://scripts/world/targets.gd")
var cfg=preload("res://scripts/settings/preferences.gd").new()
var session=preload("res://scripts/networking/session.gd").new()
var discovery=preload("res://scripts/networking/discovery.gd").new()
var router=preload("res://scripts/networking/router.gd").new()
var room=preload("res://scripts/networking/room.gd").new()
var sound
var clock
var cam
var field
var markers
var menu
var hud
var dedicated:bool=false
var probing:bool=false
var generation:int=0
var preview_body
var preview_gun
var studio:Node3D
var heading:float=0
var stage:SubViewport
var stage_cam:Camera3D
var closing:bool=false
# Set to look at the field without a match, for the benchmark and the picture tools.
var showing:bool=false
var display_gun:bool=false
var hanging:=false
var rehearsing:=false
var loads:=0
var display_gear:Array=[]
var scoped:bool=false
var tactical:bool=false
var toggled:bool=false
var stance:int=0
var sprinting:bool=false
var edges:int=0
var watched_id:int=0
var ragdolls:Array=[]
var scope=preload("res://scripts/ui/scope.gd").new()
var glass=preload("res://scripts/ui/glass.gd").new()
var tells
var glasses:bool=false
var told_optic:int=-1
var bullet=preload("res://scripts/combat/bullet_cam.gd").new()
var benchmark:bool=false
var sample_ms:Array=[]
var bench_time:float=0
var bench_stamp:int=0
var bench_gpu:float=0
var bench_cpu:float=0
var bench_draw:float=0
var last_report:String=""
var controlled_life:int=-1
var heard_phase:=""
var heard_second:=0
var finale_shown:=false
var targets
var shot_pending:float=0
var last_rotation:Vector2

func _ready()->void:
	var args:=OS.get_cmdline_user_args()
	dedicated=args.has("--server")
	probing=probing or args.has("--probe")
	session.name="Match"
	add_child(session)
	session.need_world.connect(load_world)
	session.fresh.connect(start_over)
	discovery.session=session
	add_child(discovery)
	add_child(router)
	router.changed.connect(router_changed)
	room.session=session;room.router=router
	add_child(room)
	room.changed.connect(room_changed)
	room.found.connect(session.meet)
	room.missed.connect(session.no_way)
	session.wanted.connect(room.seek)
	session.closed.connect(func(_why):router.close();room.close())
	if dedicated:
		server(args)
		return
	cfg.read()
	if !probing:
		if !HuntPrefs.placed:cfg.apply_display()
	else:cfg.locked=true;cfg.house={};cfg.values=cfg.DEFAULT.duplicate();cfg.keys=cfg.BINDINGS.duplicate();cfg.keys_apply()
	clock=preload("res://scripts/world/sky_clock.gd").new()
	add_child(clock)
	cam=preload("res://scripts/movement/view.gd").new()
	cam.cfg=cfg;add_child(cam)
	sound=preload("res://scripts/audio/sound.gd").new()
	add_child(sound)
	get_tree().auto_accept_quit=false
	open_stage()
	preview_body=Body.new();studio.add_child(preview_body)
	preview_gun=Gun.new();studio.add_child(preview_gun)
	var layer:=CanvasLayer.new()
	add_child(layer)
	scope.game=self
	layer.add_child(glass);glass.setup(self)
	hud=preload("res://scripts/ui/hud.gd").new()
	layer.add_child(hud);hud.setup(self)
	menu=preload("res://scripts/ui/menus.gd").new()
	layer.add_child(menu);menu.init(self)
	session.effect.connect(event)
	discovery.changed.connect(menu.refresh_servers)
	add_child(bullet);bullet.setup(self)
	apply_settings()
	# No map is in memory yet. The first one loads when a match is opened or joined.
	menu.home()
	# The loadout page opens at once with the kit that was worn last.
	var v:Dictionary=cfg.values
	Wardrobe.want(v.suit,v.gun,K.wrapped(v.suit,v.wrap),v["build%d"%v.gun])
	if args.has("--benchmark"):begin_benchmark()

func open_online()->void:
	if session.is_host and !session.loopback:
		router.open(session.port);room.host()
func room_changed()->void:
	if menu:menu.refresh_online()
	elif dedicated and room.state=="ready":print("Room code ",room.pretty(room.code))

func router_changed()->void:
	# The router knows which network adapter actually faces it.
	if session.active and session.is_host and !router.lan_ip.is_empty():session.address=router.lan_ip
	if menu:menu.refresh_online()
	elif dedicated:
		if router.state=="open":print("Online address ",router.public_ip,":",router.public_port)
		elif router.state=="failed":print("Online setup failed. ",router.why)

func server(args:PackedStringArray)->void:
	var rules:=R.DEFAULT.duplicate()
	var password:=""
	for arg in args:
		var value:=arg.get_slice("=",1)
		match arg.get_slice("=",0):
			"--port":session.port=clampi(value.to_int(),1024,65535)
			"--mode":rules.mode=clampi(value.to_int(),0,R.MODES.size()-1);rules.limit=R.LIMITS[rules.mode];rules.respawn=R.RESPAWN[rules.mode]
			"--season":rules.season=clampi(value.to_int(),0,1)
			"--size":rules.size=clampi(value.to_int(),0,R.SIZES.size()-1)
			"--max":rules.max=clampi(value.to_int(),2,16)
			"--lan":rules.public=true
			"--warmup":rules.warmup=value!="0"
			"--password":password=value
	session.stage_changed.connect(func():
		print("Server ",session.stage," / ",session.people.size()," players")
		if session.stage=="lobby" and field:clear_land())
	if args.has("--online") and !args.has("--local"):await room.probe(session.port)
	var result:int=session.host("",password,rules,[0,0,-1],true,args.has("--local"))
	if result!=OK:
		printerr("Unable to bind UDP ",session.port)
		get_tree().quit(2)
	else:print("Ghillie Hunt  /  ",R.title(rules),"  /  UDP ",session.port)
	Engine.max_fps=60
	if result==OK and args.has("--online"):open_online()

func apply_settings()->void:
	sound.volume(cfg.values)
	cam.lens.dof_blur_far_enabled=cfg.values.soft_focus
	clock.post.set_shader_parameter("blur",Vector2.ZERO)
	cfg.apply_render(get_viewport(),clock.env,clock.sun,field)
	clock.settings(cfg.values,session.rules.weather if session.active else 0)
	Engine.max_fps=cfg.values.cap if !menu.visible else cfg.values.menu_cap

func clear_land()->void:
	generation+=1
	if !dedicated:bullet.clear_all()
	ragdolls.clear()
	for p in session.players.values():p.mesh_body=null
	targets=null
	if field:
		field.queue_free()
		field=null
	markers=null;tells=null

func build_land(r:Dictionary,visible_world:bool)->void:
	clear_land()
	var token:=generation
	await get_tree().process_frame
	if token!=generation:return
	Wardrobe.resting=true
	while !Wardrobe.running.is_empty():
		await get_tree().process_frame
		if token!=generation:return
	field=Land.new()
	add_child(field)
	if clock:clock.winter=R.winter(r)
	await field.build(r,visible_world)
	if token==generation:Wardrobe.resting=false
	if clock:clock.thin=.25;clock.last_hour=-8
	if !dedicated and token==generation:
		field.fauna.cry.connect(sound.call_out)
		apply_settings()

func load_world()->void:
	loads+=1
	var turn:=loads
	var r:Dictionary=session.rules
	if !field or !field.built or field.winter!=R.winter(r) or field.radius!=R.radius(r):
		await build_land(r,!dedicated)
	r=session.rules
	if turn!=loads or session.stage!="loading" or !field or !field.built or field.winter!=R.winter(r) or field.radius!=R.radius(r):return
	if !dedicated:
		strip()
		apply_settings()
		markers=Marks.new();field.add_child(markers)
		markers.setup(field,session)
		tells=preload("res://scripts/combat/tells.gd").new()
		markers.add_child(tells);tells.setup(self)
		if field.winter:
			var tracks=preload("res://scripts/world/tracks.gd").new()
			markers.add_child(tracks);tracks.setup(field,session)
		var signs=preload("res://scripts/world/signs.gd").new()
		markers.add_child(signs);signs.setup(field,session)
		await hud.radar.bake(self)
		if turn!=loads or session.stage!="loading" or !markers or !field or !field.built:return
		hud.clear()
		cam.focused=-1
		watched_id=0;controlled_life=-1
		# Everybody's suit and rifle is finished before the first one is seen.
		dress()
		while !Wardrobe.idle():
			await get_tree().process_frame
			Wardrobe.work()
		if turn!=loads or session.stage!="loading" or !field or !field.built:return
		await rehearse()
		if turn!=loads or session.stage!="loading" or !field or !field.built:return
	session.world_ready(field)

# The graphics card prepares each material the first time it is drawn. Draw the
# field, a hunter, a rifle and what a shot throws up once, behind the loading
# screen, so that none of it stops the picture later.
func rehearse()->void:
	rehearsing=true
	var token:=generation
	var at:Vector2=field.bases[1] if field.bases.size()>1 else Vector2.ZERO
	var spot:=Vector3(at.x,field.floor_at(at.x,at.y),at.y)
	var gear:Array=K.full(session.kit)
	var wrap:int=K.wrapped(gear[0],gear[2])
	var extras:=Node3D.new();markers.add_child(extras)
	var body:=Body.new();extras.add_child(body)
	body.setup(gear[0],gear[1],wrap,gear[3])
	body.position=spot+Vector3(0,0,-4)
	body.pose(0.,0.,0.,0.,false,false,false,0.)
	body.gun_view.fire()
	var held:=Gun.new();extras.add_child(held)
	held.setup(gear[1],wrap,gear[0],-1,gear[3]);held.fire()
	var slug:MeshInstance3D=Gun.F.instance(extras,bullet.slug.mesh,spot+Vector3(.4,1.5,-2.))
	Gun.F.instance(extras,bullet.wake.mesh,slug.position)
	Gun.F.instance(extras,tells.spark(0).mesh,slug.position)
	tells.spark(0).queue_free();tells.sparks.erase(0)
	var was:int=cfg.values.aa
	cam.keep_aspect=Camera3D.KEEP_WIDTH
	cam.position=spot+Vector3.UP*1.65
	for i in 8:
		if i==0 or i==4:
			for k in 3:
				tells.impacts.puff(spot+Vector3(0,1.5,-3),Vector3.UP,Color(.5,.5,.5,.4),.1,.5,1.)
				tells.impacts.chip(k,spot+Vector3(0,1.5,-3),Vector3.UP,Color.GRAY,.03,1.)
		# Four ways round, near and through a scope.
		cam.fov=cam.optic_fov(cfg.values.fov,1 if i<4 else 8)
		cam.rotation=Vector3(0,i*PI*.5,0)
		if i==4 and cfg.values.scope_aa!=was:cfg.aa(get_viewport(),cfg.values.scope_aa)
		held.transform=cam.transform*Transform3D(Basis.IDENTITY,Vector3(.25,-.2,-.5))
		held.report_age=0.;held.animate(0.,0.);body.gun_view.animate(0.,0.)
		for k in 2:await get_tree().process_frame
		if token!=generation or session.stage!="loading" or !is_instance_valid(extras):break
	if is_instance_valid(extras):extras.queue_free()
	if tells:tells.impacts.clear()
	if cfg.values.scope_aa!=was:cfg.aa(get_viewport(),was)
	rehearsing=false

# Ask for the kit of everyone here. Each is made once, in the background.
func dress()->void:
	for p in session.players.values():Wardrobe.want(p.suit,p.gun,p.wrap,p.build)
	for who in session.people.values():
		if !who.has("kit"):continue
		var k:Array=K.full(who.kit)
		Wardrobe.want(k[0],k[1],K.wrapped(k[0],k[2]),k[3])

# Entering the field, and going from warm-up to the match without loading again.
func start_over()->void:
	if is_instance_valid(targets):targets.queue_free()
	targets=null
	if session.warm and session.plates.size()>1 and is_instance_valid(field):
		targets=Targets.new();field.add_child(targets)
		targets.setup(session.plates,!dedicated)
	if dedicated:return
	bullet.clear_all()
	for rag in ragdolls:
		if is_instance_valid(rag):rag.queue_free()
	ragdolls.clear()
	if markers:
		for id in markers.tracers.keys():markers.end_trace(id)
		if !session.warm:markers.dress()
	if tells:tells.clear()
	glass.clear();glasses=false;told_optic=-1
	hud.clear();hud.wheel=false
	edges=0;stance=0;toggled=false;sprinting=false;tactical=false
	shot_pending=0;controlled_life=-1;watched_id=0;cam.focused=-1
	finale_shown=false

func strip()->void:
	bullet.clear_all()
	if is_instance_valid(targets):targets.queue_free()
	targets=null
	if markers:
		markers.queue_free();markers=null;tells=null
		for p in session.players.values():
			if is_instance_valid(p.mesh_body):p.mesh_body.queue_free()
			p.mesh_body=null
		for rag in ragdolls:
			if is_instance_valid(rag):rag.queue_free()
		ragdolls.clear()

func to_lobby()->void:
	strip()
	clock.settings(cfg.values,0)

func return_home()->void:
	to_lobby()
	clock.settings(cfg.values,0)

func on_menu(kind:String)->void:
	if kind!="browse":discovery.stop()
	edges=0;hud.wheel=false;hud.score_visible=false;tactical=false
	toggled=false;sprinting=false;cam.ads=false;glasses=false
	Engine.max_fps=cfg.values.cap if kind=="" else cfg.values.menu_cap
	if kind!="":
		cam.scope(false);scoped=false
		cam.weapon.hide()
	stage.render_target_update_mode=SubViewport.UPDATE_ALWAYS if kind=="loadout" else SubViewport.UPDATE_DISABLED
	if kind=="":cam.focused=-1

func preview(gear:Array,rifle:bool)->void:
	var skin:int=gear[0]
	gear=K.full(gear)
	var wrap:int=K.wrapped(skin,gear[2])
	if rifle!=display_gun:heading=0.0
	display_gear=gear.duplicate()
	var was:=display_gun
	display_gun=rifle
	# The kit on show stays until the new one is made.
	hanging=!Wardrobe.ready(skin,gear[1],wrap,gear[3])
	if hanging:
		# Kits passed over on the way are not made. Players ask for theirs every frame.
		Wardrobe.waiting.clear()
		Wardrobe.want(skin,gear[1],wrap,gear[3])
		if rifle==was and (preview_gun.barrel if rifle else preview_body.style>=0):return
		Wardrobe.settle()
	preview_gun.visible=rifle;preview_body.visible=!rifle
	if rifle:
		preview_gun.setup(gear[1],wrap,-1,-1,gear[3])
		preview_gun.rotation.y=PI*.5
		preview_gun.position.x=(-preview_gun.muzzle.z-.38)*.5
	else:preview_body.setup(skin,gear[1],wrap,gear[3])

func choose(gear:Array)->void:
	if !session.gear_ok(gear):return
	gear=K.full(gear)
	cfg.values.suit=gear[0];cfg.values.gun=gear[1];cfg.values.wrap=gear[2]
	cfg.values["build%d"%gear[1]]=gear[3]
	if !probing:cfg.save()
	if session.active:session.outfit(gear)

# A small room of its own for the hunter and the rifle on the loadout page, so it
# needs no map and looks the same before and during a match.
func open_stage()->void:
	stage=SubViewport.new();add_child(stage)
	stage.own_world_3d=true;stage.transparent_bg=true
	stage.msaa_3d=Viewport.MSAA_4X
	stage.render_target_update_mode=SubViewport.UPDATE_DISABLED
	var air:=WorldEnvironment.new();air.environment=Environment.new()
	air.environment.background_mode=Environment.BG_COLOR;air.environment.background_color=Color(.03,.035,.03,0)
	air.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	air.environment.ambient_light_color=Color("b9c6cf");air.environment.ambient_light_energy=.42
	air.environment.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	stage.add_child(air)
	for v in [[Vector3(-38,-42,0),"ffe9cc",1.55,true],[Vector3(-14,152,0),"cfe0f2",.9,false]]:
		var lamp:=DirectionalLight3D.new();lamp.rotation_degrees=v[0]
		lamp.light_color=Color(v[1]);lamp.light_energy=v[2];lamp.shadow_enabled=v[3]
		stage.add_child(lamp)
	stage_cam=Camera3D.new();stage.add_child(stage_cam)
	stage_cam.fov=44;stage_cam.near=.05;stage_cam.current=true
	studio=Node3D.new();stage.add_child(studio)

func showroom()->void:
	if hanging and Wardrobe.idle():preview(display_gear,display_gun)
	var area:Vector2=Vector2(get_window().size).max(Vector2(64,64))
	if stage.size!=Vector2i(area):stage.size=Vector2i(area)
	var depth:=3.25 if !display_gun else 3.04
	var side:float=depth*tan(deg_to_rad(stage_cam.fov*.5))*area.aspect()*.365
	stage_cam.position=Vector3(-side,1.24,depth)
	stage_cam.rotation=Vector3(-.073,0,0)
	studio.position=Vector3(0,.99 if display_gun else .02,0)
	if display_gun:
		studio.rotation=Vector3(.09,heading-.17,.14)
		studio.scale=Vector3.ONE*1.03
	else:
		studio.scale=Vector3.ONE
		studio.rotation=Vector3(0,PI-.51+heading,0)
		preview_body.pose(get_process_delta_time(),0,0,-.21,false,false,true,0)

func magnification()->int:return cam.powers[cam.zoom]
func watched():
	var me=session.me()
	if !me or !me.out:return me
	var p=session.players.get(watched_id)
	if p and p.alive() and (!R.teamed(session.rules) or p.team==me.team):return p
	for q in session.players.values():
		if q.alive() and (!R.teamed(session.rules) or q.team==me.team):
			watched_id=q.pid
			return q
	return me
func watch_label()->String:
	var p=watched()
	return p.callsign if p and p.alive() else "Waiting for next round"
func cycle_watch()->void:
	var me=session.me()
	if !me or !me.out:return
	var ids:Array=session.players.keys()
	for i in range(1,ids.size()+1):
		var p=session.players[ids[(ids.find(watched_id)+i)%ids.size()]]
		if p.alive() and (!R.teamed(session.rules) or p.team==me.team):
			watched_id=p.pid;return

func wheel(value:bool,select:bool=false)->void:
	if select and hud.hovered>=0:
		var gear:Array=cfg.kit()
		gear[0]=hud.hovered
		# The rifle changes with the suit.
		gear[2]=-1
		choose(gear)
	hud.wheel=value
	if value:
		hud.hovered=-1
		tactical=false
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
		get_viewport().warp_mouse(get_viewport().get_visible_rect().size*.5)
	elif !probing:Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func _notification(what:int)->void:
	if what==NOTIFICATION_WM_CLOSE_REQUEST and !dedicated:quit_game()
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and !dedicated and !probing and menu and !benchmark and menu.screen=="" and session.stage=="field":
		menu.pause_menu()

func _input(e:InputEvent)->void:
	if closing or dedicated or !menu:return
	if menu.key_input(e):
		get_viewport().set_input_as_handled()
		return
	if e.is_echo():return
	if benchmark:
		if e.is_action_pressed("pause"):end_benchmark()
		return
	# Any press ends the slow-motion shot and still does its usual job.
	if bullet.playing:
		if (e is InputEventKey or e is InputEventMouseButton) and e.pressed and !e.is_echo():bullet.stop()
		elif e is InputEventMouseMotion:bullet.nudge(e.screen_relative.length())
	if e.is_action_pressed("pause") or (e is InputEventKey and e.pressed and e.keycode==KEY_ESCAPE):
		if hud.wheel:wheel(false)
		elif tactical:tactical=false
		else:menu.escape()
		get_viewport().set_input_as_handled()
		return
	if e.is_action_pressed("fullscreen") and menu.screen!="settings":
		cfg.values.display=1 if cfg.values.display==0 else 0
		cfg.apply_display()
		if !probing:cfg.save()
	if e.is_action_pressed("stats"):
		cfg.values.meter=!cfg.values.meter
		if !probing:cfg.save()
	if session.warm and session.stage=="field" and menu.screen in ["","lobby"] and !hud.wheel:
		if e.is_action_pressed("ready"):
			ready_toggle();return
		if e.is_action_pressed("lobby"):
			if menu.screen=="":menu.lobby()
			else:menu.resume()
			return
	if menu.screen=="loadout":
		if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:menu.rotating=e.pressed and e.position.x>540
		if menu.rotating and e is InputEventMouseMotion:heading+=e.relative.x*.011
	if menu.screen!="" or session.stage!="field":return
	if hud.wheel:
		if e is InputEventKey and e.pressed and e.keycode>=KEY_0 and e.keycode<=KEY_9:
			hud.hovered=posmod(e.keycode-KEY_1,10)
			wheel(false,true)
		elif e.is_action_released("ghillie") or e.is_action_pressed("fire"):wheel(false,true)
		return
	if e.is_action_pressed("ghillie"):wheel(true);return
	if e.is_action_pressed("map"):tactical=!tactical;return
	if e.is_action_pressed("interact"):cycle_watch()
	if e is InputEventMouseMotion:
		if !tactical:cam.turn(e.screen_relative)
		return
	if tactical:return
	if e.is_action_pressed("camera"):
		cfg.values.view=1-cfg.values.view
		if !probing:cfg.save()
	if e.is_action_pressed("crouch"):stance=0 if stance==1 else 1
	if e.is_action_pressed("prone"):stance=0 if stance==2 else 2
	if e.is_action_pressed("sprint"):
		sprinting=!sprinting;stance=0
		# Nobody runs with binoculars at the eyes.
		if glasses:glasses=false;sound.ui("glass_down")
	if e.is_action_pressed("slide"):edges|=H.SLIDE;stance=0
	if e.is_action_pressed("jump"):edges|=H.JUMP;stance=0
	var me=session.me()
	if e.is_action_pressed("glass") and me and me.alive():
		glasses=!glasses;toggled=false
		sound.ui("glass_up" if glasses else "glass_down")
	if e.is_action_pressed("fire"):
		if glasses:
			if me and me.alive() and cam.scoped:glass.find_range(me)
		else:
			edges|=H.FIRE
			if me and me.alive() and me.magazine<=0 and me.reload<=0 and me.bolt<=0 and cam.dry():whisper("dry",me.eye_pos(),-10.)
	if e.is_action_pressed("mark") and me and me.alive() and glasses and cam.scoped:glass.spot(me)
	if e.is_action_pressed("throw"):edges|=H.THROW
	for step in [["zero_up",25],["zero_down",-25]]:
		if me and e.is_action_pressed(step[0]):
			var next:=clampi(me.zero+step[1],50,300)
			if next!=me.zero:
				me.zero=next;sound.ui("dial")
				if !cam.scoped:hud.say("Zero %d m"%next,1.1)
	if e.is_action_pressed("reload"):edges|=H.LOAD
	if e.is_action_pressed("aim"):
		if glasses:glasses=false;sound.ui("glass_down")
		toggled=!toggled
	if e.is_action_pressed("zoom_in"):cam.zoom=mini(2,cam.zoom+1)
	if e.is_action_pressed("zoom_out"):cam.zoom=maxi(0,cam.zoom-1)
	for i in 3:
		if e.is_action_pressed("rifle_"+str(i+1)):
			choose(cfg.kit(i))

func ready_toggle()->void:
	var mine=session.people.get(session.local_id)
	if mine:session.ready_up(mine.team,!mine.ready)

func _physics_process(_dt:float)->void:
	if dedicated or session.stage!="field":return
	var p=session.me()
	if !p or !p.alive() or p.life==0:return
	if controlled_life!=p.life or cam.focused!=p.pid:
		controlled_life=p.life
		cam.reset(p)
		stance=0;toggled=false;glasses=false
	# Others see a flash by how far the scope is turned up, whichever it is.
	var power:int=p.arm().powers[cam.zoom]
	var turned:=0 if power<7 else 1 if power<11 else 2
	if turned!=told_optic:
		told_optic=turned;p.optic=turned;session.tune(turned)
	var wish:=Vector2.ZERO
	var keys:=0
	cam.ads=false
	if menu.screen=="" and !hud.wheel and !tactical:
		wish=Input.get_vector("left","right","back","forward")
		keys=edges
		if (sprinting if cfg.values.toggle_run else Input.is_action_pressed("sprint")):keys|=H.SPRINT
		if Input.is_action_pressed("jump"):keys|=H.JUMP;stance=0
		cam.ads=Input.is_action_pressed("aim") if cfg.values.hold_aim else toggled
		if cam.ads:keys|=H.ADS
		elif glasses:keys|=H.GLASS
		if Input.is_action_pressed("breath"):keys|=H.BREATH
	edges=0
	var cmd:=PackedFloat32Array([0,0,wish.x,wish.y,cam.yaw+cam.sway.x,cam.pitch+cam.sway.y,stance,keys])
	if keys&H.FIRE:
		var target:Vector3=cam.aim_point(p,session.rules)
		if session.rules.get("aligned_strafe",false):
			cmd.append_array(PackedFloat32Array([target.x,target.y,target.z]))
		else:
			# Older hosts accept only eight fields. Preserve world-space movement
			# while sending a converged firing direction for this one command.
			var line:Vector3=target-p.eye_pos()
			if line.dot(-cam.basis.z)>.035:
				var heading:=atan2(-line.x,-line.z)
				var local:=Vector3(wish.x,0,-wish.y).rotated(Vector3.UP,cmd[4]-heading)
				cmd[2]=clampf(local.x,-1.,1.);cmd[3]=clampf(-local.z,-1.,1.)
				cmd[4]=heading;cmd[5]=clampf(atan2(line.y,Vector2(line.x,line.z).length()),-1.55,1.55)
	session.action(cmd)

func event(kind:String,a:Array)->void:
	if kind=="note":
		hud.say(a[0])
		if session.stage=="field":sound.ui("start" if str(a[0]).ends_with("LIVE") else "note")
		return
	if kind=="count":
		if a[1]:
			hud.say("Countdown stopped");sound.ui("back")
		menu.refresh_count()
		return
	if !markers or session.stage!="field":return
	if kind=="plate":
		if !is_instance_valid(targets):return
		targets.hit(a[0],a[3])
		sound.plate(a[1],cam.position.distance_to(a[1]))
		if a[2]==session.local_id and session.me():
			hud.steel(session.me().eye_pos().distance_to(a[1]))
		return
	var p=session.players.get(a[0]) if kind in ["shot","predicted","reload"] else null
	match kind:
		"shot","predicted":
			var fitted:int=a[6] if a.size()>6 else 0
			if kind=="shot":
				markers.trace(a)
				tells.shot(a)
				bullet.note_shot(a)
			if p==session.me():
				if kind=="shot" and !session.is_host and shot_pending>0:
					shot_pending=0;return
				if kind=="predicted":shot_pending=.72
				cam.fire(a[1],fitted,p.brace)
			if p and is_instance_valid(p.mesh_body):p.mesh_body.gun_view.fire()
			sound.shot(a[2],a[3],cam.position,a[1],p==session.me(),K.rifle(a[1],fitted).speed*session.rules.speed,cam.get_world_3d().direct_space_state,K.rifle(a[1],fitted).muzzle)
		"stone":
			tells.throw_stone(a)
			whisper("stone_throw",a[1],-5.)
			if a[0]==session.local_id:cam.toss()
			var thrower=session.players.get(a[0])
			if thrower and is_instance_valid(thrower.mesh_body):thrower.mesh_body.toss()
		"stone_land":
			tells.stone_land(a[0])
			whisper("stone_land",a[0],1.)
		"mark":
			glass.note(a)
			sound.ui("mark")
		"reload":
			if p:sound.reload_at(p.eye_pos(),p.gun,p==session.me(),p.arm().reload_time)
		"impact":
			markers.end_trace(a[4])
			tells.impact(a)
			sound.land_round(a[0],a[3]!=0)
			bullet.landed(a)
			if a[2]==session.local_id and a[3]:
				if hud.ping_time<=0:hud.ping_time=.21;hud.ping_tag=false
				if !hud.ping_tag or hud.ping_time<.2:sound.ui("hit")
		"down":
			var q=session.players.get(a[1])
			if !q:return
			var shooter=session.players.get(a[0])
			hud.record(shooter,q,session.me())
			if q==session.me():sound.ui("down")
			# My own takedown waits for the bullet camera, which plays the tag itself.
			if bullet.fallen(shooter,q,a[2]):return
			if q!=session.me() and shooter==session.me():sound.ui("tag")
			if is_instance_valid(q.mesh_body):
				var sk=q.mesh_body.fall(field,q.velocity,session.rules.ragtime)
				keep_ragdoll(sk);bullet.note_rag(sk)

# Sounds that may not be there yet.
func whisper(key:String,at:Vector3,vol:float)->void:
	if sound.bank.has(key) or sound.bank.has(key+"0"):sound.emit(key if sound.bank.has(key) else key+"0",at,vol)

func keep_ragdoll(sk)->void:
	ragdolls=ragdolls.filter(func(o):return is_instance_valid(o))
	while !ragdolls.is_empty() and ragdolls.size()>=session.rules.ragmax:ragdolls.pop_front().queue_free()
	ragdolls.append(sk)

func pose_players(dt:float,actor)->void:
	var mine=session.me()
	var seen_at:float=session.view_time()
	for p in session.players.values():
		if p!=actor:p.render_pose(dt,p==mine,seen_at)
		if !is_instance_valid(p.mesh_body):
			p.mesh_body=Body.new()
			markers.add_child(p.mesh_body)
			p.mesh_body.wearer=p
		var model=p.mesh_body
		if model.style!=p.suit or model.gun_view.model!=p.gun or model.gun_view.wrap!=p.wrap or model.gun_view.build!=p.build:
			if model.style<0 or Wardrobe.ready(p.suit,p.gun,p.wrap,p.build):model.setup(p.suit,p.gun,p.wrap,p.build)
		model.visible=p.alive() and p.life>0 and (p!=actor or (p!=mine or cfg.values.view==1) and cam.aim<.49 and cam.chase_distance>.54)
		model.position=p.visual
		if p==mine and actor==mine:
			p.facing=cam.yaw
			p.elevation=cam.pitch+cam.sway.y
		model.rotation.y=p.facing
		if !model.visible and (p!=mine or !p.alive()):continue
		var moving:=Vector2(p.velocity.x,p.velocity.z).length()
		var travel:Vector3=model.basis.transposed()*p.velocity
		model.pose(dt,p.posture,moving,p.elevation,p.air,p.sliding>0,p.aiming,0 if p.reload<=0 else 1-p.reload/p.arm().reload_time,travel)

# The last ten seconds tick, and the end of a match has its own sound.
func call_match()->void:
	var m=session.match_state
	if m.phase=="over" and heard_phase=="live" and !bullet.playing and !finale_shown:
		finale_shown=true
		bullet.finale()
	if m.phase!="over":finale_shown=false
	if bullet.playing:return
	if m.phase!=heard_phase:
		if m.phase=="over":
			var end:String=hud.verdict(session,m,session.me())[0] if session.me() else ""
			sound.ui("win" if end=="VICTORY" else "lose" if end=="DEFEAT" else "note")
		heard_phase=m.phase
	var second:=ceili(m.left)
	if session.countdown>0:
		second=ceili(session.countdown)
		if second!=heard_second and second>0:sound.ui("tick")
	if m.phase=="live" and second<=10 and second!=heard_second and second>0:sound.ui("tick")
	heard_second=second

func _process(dt:float)->void:
	if closing or dedicated or !menu:return
	if session.active:dress()
	Wardrobe.work()
	if menu.screen=="loadout":showroom()
	# Menus stand on a picture. The world is neither drawn nor run behind them.
	var outside:bool=benchmark or showing or rehearsing or session.stage=="field"
	if get_viewport().disable_3d==outside:get_viewport().disable_3d=!outside
	if field:
		field.visible=outside
		field.process_mode=Node.PROCESS_MODE_INHERIT if outside or session.stage=="loading" else Node.PROCESS_MODE_DISABLED
	if !outside or !field or !field.built:
		sound.update(dt,Vector3.ZERO,.8,0,null,null)
		return
	shot_pending-=dt
	var hour:float=7.55
	var actor=null
	if benchmark:
		bench_frame(dt)
	elif session.stage=="field" and session.match_state:
		hour=session.match_state.day
		actor=watched()
		if actor:
			cam.keep_aspect=Camera3D.KEEP_WIDTH
			# Sample motion once. Use this frame's camera for body visibility,
			# recoil and shoulder alignment, including on the first frame of ADS.
			var local:bool=actor==session.me()
			actor.render_pose(dt,local,session.view_time())
			cam.frame(dt,actor,local)
			pose_players(dt,actor)
			scoped=cam.scoped
			bullet.step(dt)
			sound.hear(dt,session.players,actor,cam.position,field)
			call_match()
			hud.score_visible=Input.is_action_pressed("scores")
	var facing:=Vector2(cam.rotation.y,cam.rotation.x)
	if cfg.values.blur>0:
		var spin:=Vector2(angle_difference(last_rotation.x,facing.x),last_rotation.y-facing.y)
		clock.post.set_shader_parameter("blur",spin.limit_length(.025)*cfg.values.blur*.36 if actor and !bullet.playing else Vector2.ZERO)
	last_rotation=facing
	clock.update(hour,bullet.eye.global_position if bullet.playing else cam.position)
	var shade:float=field.overhead(cam.position,clock.sun.global_basis.z)
	var target:float=1.+clock.daylight*(shade*.26-.034)
	cam.lens.exposure_multiplier=lerpf(cam.lens.exposure_multiplier,target,1.-exp(-dt*1.89))
	field.atmosphere(actor.visual if actor else Vector3(0,-100,0),clock.weather,dt)
	sound.update(dt,cam.position,clock.daylight,clock.weather,actor,field)

func open_field(r:Dictionary=R.DEFAULT)->void:
	showing=true
	if !field or !field.built or field.winter!=R.winter(r) or field.radius!=R.radius(r):await build_land(r,true)

func begin_benchmark()->void:
	if benchmark or session.active:return
	menu.loading()
	await open_field()
	showing=false
	if session.active or menu.screen!="loading":return
	benchmark=true
	sample_ms.clear()
	bench_time=0;bench_cpu=0;bench_gpu=0;bench_draw=0
	bench_stamp=Time.get_ticks_usec()
	menu.panel("")
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	Engine.max_fps=0

func bench_frame(dt:float)->void:
	bench_time+=dt
	var now:=Time.get_ticks_usec()
	if bench_time>1:
		sample_ms.append(float(now-bench_stamp)*.001)
		var rid:=get_viewport().get_viewport_rid()
		bench_gpu+=RenderingServer.viewport_get_measured_render_time_gpu(rid)
		bench_cpu+=RenderingServer.viewport_get_measured_render_time_cpu(rid)
		bench_draw+=Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	bench_stamp=now
	var x:=sin(bench_time*.21)*39.0
	var z:=cos(bench_time*.21)*39.0
	cam.keep_aspect=Camera3D.KEEP_WIDTH
	cam.fov=cam.optic_fov(cfg.values.fov,4 if bench_time>11.0 and bench_time<14.0 else 1)
	cam.position=Vector3(x,field.floor_at(x,z)+1.69,z)
	cam.look_at(Vector3(0,2,0))
	if bench_time>=16:end_benchmark()

func end_benchmark()->void:
	benchmark=false
	var n:=sample_ms.size()
	if n>0:
		sample_ms.sort()
		last_report="%d FPS avg  •  %.1f ms P95  •  GPU %.1f ms"%[roundi(1000*n/sample_ms.reduce(func(t,x):return t+x,0.0)),sample_ms[floori(.95*n)],bench_gpu/n]
		print("BENCH  ",last_report,"  frames ",n,"  render CPU ms ",bench_cpu/n,"  draws ",bench_draw/n,"  P99 ",sample_ms[floori(.99*n)])
	menu.home(last_report)
	if OS.get_cmdline_user_args().has("--benchmark"):quit_game()

func quit_game()->void:
	if closing:return
	closing=true
	Wardrobe.close()
	if sound:sound.shutdown()
	if session.active:session.leave()
	# Let the audio thread retire playing streams before device teardown.
	await get_tree().create_timer(.14).timeout
	# Give the router a moment to close the forwarded port.
	var limit:=Time.get_ticks_msec()+4000
	while (!router.idle() or session.parting) and Time.get_ticks_msec()<limit:await get_tree().process_frame
	get_tree().quit()
