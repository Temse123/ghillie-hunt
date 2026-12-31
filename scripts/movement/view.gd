class_name HuntView
extends Camera3D
const H=preload("res://scripts/movement/hunter.gd")
const K=preload("res://resources/kit.gd")
const Gun=preload("res://scripts/combat/rifle.gd")
const LEVELS=[4,8,12]
const Shots=preload("res://scripts/combat/flight.gd")
const GLASS_POWER=8.
const SCALE=.19
var weapon=Gun.new()
var cfg
var lens:=CameraAttributesPractical.new()
var yaw:float=0
var pitch:float=0
var zoom:int=0
var aim:float=0
var power:float=1
var height:float=1.65
var ads:bool=false
var kick:float=0
var sway:Vector2
# Binoculars on their way up, 0 to 1.
var glass:float=0
# Steadiness of the hands, and the running time of breath and pulse.
var unrest:float=.0016
var lungs:float=0
var pulse:float=0
var gait:float=0
var gait_gain:float=0
var time:float=0
var scoped:bool=false
var last_kit:Vector3i=Vector3i(-1,-1,-1)
var chase_distance:float=0
var query:=PhysicsRayQueryParameters3D.new()
var boom:=PhysicsShapeQueryParameters3D.new()
var camera_shell:=SphereShape3D.new()
const SIGHT_RANGE=1150.0
var focused:int=-1
var stir:=0.
var ground:=0.
var focus_life:int=-1

func _ready()->void:
	keep_aspect=Camera3D.KEEP_WIDTH
	near=.012
	camera_shell.radius=.18
	boom.shape=camera_shell
	boom.collision_mask=1
	far=770
	attributes=lens
	lens.dof_blur_far_distance=30
	lens.dof_blur_far_transition=65
	lens.dof_blur_amount=.06
	add_child(weapon)
	weapon.visible=false
	current=true

func reset(p)->void:
	yaw=p.yaw;pitch=p.pitch
	sway=Vector2.ZERO;kick=0;aim=0;ads=false;glass=0
	power=1;chase_distance=0
	focus_life=p.life;focused=p.pid
	height=p.eye_height()

func turn(diff:Vector2)->void:
	var v=cfg.values
	var rate:float=.00216*v.sensitivity*lerpf(1,v.ads_sens,maxf(aim,glass))/power
	yaw=wrapf(yaw-diff.x*rate,-PI,PI)
	pitch=clampf(pitch+diff.y*rate*(1 if v.invert else -1),-1.46,1.46)

func fire(gun:int)->void:
	kick=K.rifles[gun].kick*cfg.values.shake/maxf(1,sqrt(power))
	if last_kit.x>=0:weapon.fire()

func optic_fov(angle:float,ratio:float)->float:
	return rad_to_deg(2*atan(tan(deg_to_rad(angle)*.5)/ratio))

func scope(value:bool)->void:
	if value==scoped:return
	scoped=value
	if cfg.values.scope_aa!=cfg.values.aa:cfg.aa(get_viewport(),cfg.values.scope_aa if scoped else cfg.values.aa)

func shoulder_axis(orientation:Basis)->Vector3:
	return orientation.z*2.48+orientation.x*.79+Vector3.UP*.38

# The optical axis never tracks scenery. Only the shot converges on the crosshair.
func shot_target(p)->Vector3:
	var view:=Basis.from_euler(Vector3(pitch+sway.y,yaw+sway.x,0))
	var back:=shoulder_axis(view).normalized()*chase_distance
	query.from=p.visual+Vector3.UP*height+back
	query.to=query.from-view.z*SIGHT_RANGE
	query.collision_mask=3
	query.exclude=[p.get_rid()]
	var hit:=get_world_3d().direct_space_state.intersect_ray(query)
	return query.to if hit.is_empty() else hit.position

# The point sent with a shot: what lies under the crosshair, raised for the zero
# on the dial. The host still launches from its own eye and flies the round.
func aim_point(p,rules:Dictionary)->Vector3:
	var line:=-Basis.from_euler(Vector3(pitch+sway.y,yaw+sway.x,0)).z*1000.
	if cfg.values.view==1 and !scoped and chase_distance>.001:line=shot_target(p)-p.eye_pos()
	return p.eye_pos()+Shots.lift(line,Shots.rise(p.gun,rules,p.zero))

# Drift of the hands in radians. Stance, walking, a racing heart and empty lungs
# widen it; a rest or a held breath narrows it.
func tremor(dt:float,p,share:float)->Vector2:
	var speed:=Vector2(p.velocity.x,p.velocity.z).length()
	var wide:float=p.between([.0017,.0011,.0008],p.posture)*(1.+1.2*p.heart)*(1.+.3*minf(speed,5.))
	wide*=lerpf(1.,.34,p.brace)*(.2 if p.steady else 1.55 if p.breath<0. else 1.)
	unrest=lerpf(unrest,wide,1.-exp(-dt*(9. if p.steady else 3.5)))
	lungs+=dt*TAU*(0. if p.steady else .23+.32*p.heart)
	pulse+=dt*(1.05+1.35*p.heart)
	var beat:=fposmod(pulse,1.)
	var at:=Vector2(.62*sin(time*.83)+.38*sin(time*1.91+1.3),.66*sin(lungs)+.34*sin(time*1.37+.5))*unrest
	at.y+=exp(-beat*7.)*sin(beat*18.)*.00009*(1.+3.*p.heart)*lerpf(1.,.5,p.brace)
	return at*share

func frame(dt:float,p,local:bool)->void:
	if focused!=p.pid or focus_life!=p.life:reset(p)
	var v=cfg.values
	var w=K.rifles[p.gun]
	var alive:bool=p.alive()
	var third:bool=(v.view==1 or !local or !alive)
	var aiming:bool=local and ads and p.reload<=0 and alive
	var planar:=Vector2(p.velocity.x,p.velocity.z).length()
	time+=dt
	gait+=dt*minf(planar*2.3,15)
	gait_gain=lerpf(gait_gain,0 if p.air else clampf(planar*.19,0,1),1-exp(-dt*14))
	kick*=exp(-dt*11)
	aim=move_toward(aim,1 if aiming else 0,dt/w.aim_time)
	var eased:=smoothstep(0,1,aim)
	glass=move_toward(glass,1. if local and alive and p.glass else 0.,dt/.24)
	var lifted:=glass>.55
	power=lerpf(power,GLASS_POWER if lifted else lerpf(1,LEVELS[zoom],eased),1-exp(-dt*32))
	if absf(power-1)<.002:power=1
	fov=optic_fov(v.fov,power)
	scope((aim>.71 or lifted) and alive)
	sway=tremor(dt,p,maxf(eased,smoothstep(0.,1.,glass)))
	sway.y+=kick
	var look:=Vector3(pitch+sway.y,yaw+sway.x,0) if local else Vector3(p.elevation,p.facing,0)
	# Weight shifts from side to side while the body changes stance. Roll turns
	# about the line of sight, so it never moves the point of aim.
	var part:float=p.posture-floorf(p.posture)
	stir=lerpf(stir,4.*part*(1.-part),1.-exp(-dt*24.))
	ground=clampf(p.posture-1.,0.,1.)
	if !third:look.z=stir*(.034+.034*ground)*sin(p.posture*PI*1.5)*(1.-eased)*v.shake*2.
	basis=Basis.from_euler(look)
	height=lerpf(height,p.eye_height(),1-exp(-dt*31))
	var eye:Vector3=p.visual+Vector3.UP*height
	position=eye
	var bob:float=gait_gain*v.bob*(1-eased)
	if third and !scoped:
		var offset:=shoulder_axis(basis)*(1.-smoothstep(0.,.71,maxf(aim,glass)))
		# Sweep a small volume so the near plane clears trunks and cabin corners.
		# Retract on contact and ease back without rotating the player's view.
		boom.transform=Transform3D(Basis.IDENTITY,eye)
		boom.motion=offset
		var space:=get_world_3d().direct_space_state
		var safe:=space.cast_motion(boom)
		var limit:=offset.length()*safe[0]
		if chase_distance>limit:
			chase_distance=limit
		else:
			chase_distance=lerpf(chase_distance,limit,1.-exp(-dt*20.))
			if limit-chase_distance<.002:chase_distance=limit
		position=eye+offset.normalized()*chase_distance
	else:
		chase_distance=0.
	weapon.visible=!third and !scoped
	if !weapon.visible:
		if weapon.clip:weapon.animate(dt,0)
		return
	var signature:=Vector3i(p.gun,p.wrap,p.suit)
	if signature!=last_kit:
		weapon.setup(p.gun,p.wrap,p.suit)
		last_kit=signature
	var loading:float=0.0 if p.reload<=0 else 1-p.reload/w.reload_time
	weapon.animate(dt,loading)
	position_rifle(loading,bob)

# Keep the optic in the lower right at rest. The weapon's apparent field of
# view is independent of world zoom and its anchor is relative to screen height.
func position_rifle(loading:float,bob:float)->void:
	var v=cfg.values
	var bounds:=get_viewport().get_visible_rect().size
	var aspect:=bounds.aspect()
	var raised:=smoothstep(.0,.71,aim)
	var down:=1.-raised
	var focal:=tan(deg_to_rad(35.))/tan(deg_to_rad(v.weapon_fov*.5))
	var fit:=tan(deg_to_rad(fov*.5))*(16./9.)/aspect
	var projection:=Vector3(fit,fit,1.)
	var radius:float=Gun.RADIUS[weapon.model]
	var relief:float=[.433,.466,.527][weapon.model]/focal
	var depth:=lerpf(relief,radius*(.889/.46),raised)
	var pad:float=(232.*v.hud+35.)/bounds.y
	var room:=1.125*(.5*aspect-pad)-1.12*radius/relief
	var shoulder:=Vector3(clampf(room,.235,.422),-.301,0.)*depth*down
	var recoil:float=exp(-weapon.report_age*17)*down
	var rest:=Vector3(.028,.060,-.043)*down
	var swing:=Vector3(sin(gait)*.012*bob,cos(gait*2.)*.009*bob,0.)*down
	var rotation_delta:=Vector3(.047*recoil,0.,.012*sin(gait)*bob*down)
	# Bring the well up toward the middle of the view for the magazine, then
	# roll the other way so the bolt handle and the working hand are in sight.
	rotation_delta+=weapon.handling_rotation(loading)*down
	rotation_delta+=Vector3(-.20,.10,.26)*stir*down*(.55+.45*ground)
	var orientation:=Basis.from_euler(rest+rotation_delta)
	var eye:=shoulder+swing+weapon.handling_offset(loading)*down+Vector3(0.,recoil*.012-stir*down*.030,-depth+.037*recoil)
	# Pivot at the glass so it travels directly into the centered scope mask.
	var origin:=eye-orientation*Gun.EYEPIECE
	weapon.transform=Transform3D(orientation.scaled(projection*SCALE),origin*projection*SCALE)
