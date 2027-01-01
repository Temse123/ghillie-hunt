class_name HuntView
extends Camera3D
const H=preload("res://scripts/movement/hunter.gd")
const K=preload("res://resources/kit.gd")
const Gun=preload("res://scripts/combat/rifle.gd")
const LEVELS=[4,8,12]
const Shots=preload("res://scripts/combat/flight.gd")
const Spring=preload("res://scripts/movement/springs.gd")
const Hands=preload("res://scripts/combat/hands.gd")
const GLASS_POWER=8.
const SCALE=.19
# Metres to a step, as the footsteps in sound.gd count them: walk, run, crouch, crawl.
const STRIDE=[1.62,2.05,1.02,.95]
# Raising the glasses takes this long. They meet the eyes LIFTED of the way, on the
# soft thud a third of a second into their sound.
const GLASS_TIME=.40
const LIFTED=.82
const THROW_TIME=.70
# Carries, as an offset and a turn of the rifle away from its place at rest.
const CARRY={
	"walk":[Vector3(-.004,-.012,.008),Vector3(-.030,.015,.030)],
	"crouch":[Vector3(-.010,.004,.014),Vector3(.010,.020,.055)],
	"prone":[Vector3(-.016,.010,.020),Vector3(-.015,.0,.030)],
	"crawl":[Vector3(-.075,-.018,.030),Vector3(.12,.38,-.44)],
	"sprint":[Vector3(-.110,-.040,.050),Vector3(.30,.62,.42)],
	"slide":[Vector3(-.030,.020,.050),Vector3(.10,.10,.24)],
	"air":[Vector3(-.010,.014,.020),Vector3(.060,.030,.050)],
	"wall":[Vector3(-.020,-.060,.090),Vector3(-.46,.16,.10)],
	"stow":[Vector3(-.060,-.420,.060),Vector3(-.50,.30,.42)],
	"toss":[Vector3(-.050,-.050,.010),Vector3(-.050,.10,.20)]}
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
var last_kit:Vector4i=Vector4i(-1,-1,-1,-1)
# The magnifications of the scope that is fitted.
var powers:Array=LEVELS
var chase_distance:float=0
var query:=PhysicsRayQueryParameters3D.new()
var boom:=PhysicsShapeQueryParameters3D.new()
var camera_shell:=SphereShape3D.new()
const SIGHT_RANGE=1150.0
var focused:int=-1
var stir:=0.
var ground:=0.
var focus_life:int=-1
# --- Camera. None of these turns the line of sight, only its roll and the place of
# the eye, and all of them are gone by the time the scope is up.
var recoil:=Spring.Line.new(26.,1.6)
var stoop:=Spring.Line.new(26.,.58)
var dip:=Spring.Line.new(13.,.60)
var bank:=Spring.Line.new(9.,.95)
var eye_shift:=Vector3.ZERO
var bank_roll:=0.
# --- Rifle. Positions in metres before SCALE, turns in radians.
var heading:=Spring.Angle.new(11.,.58)
var tilt:=Spring.Line.new(12.,.60)
var pose_at:=Spring.Point.new(14.,.86)
var pose_turn:=Spring.Point.new(14.,.80)
var running:=Spring.Line.new(11.,1.)
var drag:=Spring.Point.new(12.,.55)
var punch:=Spring.Point.new(25.,.50)
var twist:=Spring.Point.new(23.,.48)
var probe:=PhysicsRayQueryParameters3D.new()
var probe_wait:=0.
var wall:=0.
var calm:=1.
# Distance into the present step and which foot is down, as the ear counts them.
var way:=0.
var stride:=1.62
var foot:=0
var fall_speed:=0.
var landings:=0
var last_aim:=0.
# The reload on this PC's own clock. Ticks only correct it.
var load_clock:=0.
var toss_age:=10.
var last_wait:=0.
var held:=-1
var post_was:=0.
var post_now:=0.
var post_tick:=-1
var optics:Node3D
var glass_hands:Array[MeshInstance3D]=[]
var glass_sleeves:Array[MeshInstance3D]=[]
var glass_suit:=-1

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
	running.snap(0.);recoil.snap(0.);dip.snap(0.);bank.snap(0.)
	heading.snap(yaw);tilt.snap(pitch)
	for s in [pose_at,pose_turn,drag,punch,twist]:s.snap(Vector3.ZERO)
	way=0.;foot=0;gait=0.;gait_gain=0.;fall_speed=0.;landings=p.landed
	calm=1.;wall=0.;probe_wait=0.;last_aim=0.
	load_clock=0. if p.reload<=0. else clampf(1.-p.reload/p.arm().reload_time,0.,1.)
	toss_age=10.;last_wait=p.throw_wait;held=p.gun
	post_was=p.posture;post_now=p.posture;post_tick=Engine.get_physics_frames()
	stir=0.;ground=clampf(p.posture-1.,0.,1.)
	height=p.eye_height();stoop.snap(height);eye_shift=Vector3.ZERO
	weigh(p.arm())

# Heavier rifles lag further behind the hands and take longer to come to rest.
# Stiffer springs move sooner and settle sooner.
func weigh(rifle:FieldRifle)->void:
	var k:=rifle.heft
	heading.w=11.*k;tilt.w=12.*k
	pose_at.w=14.*k;pose_turn.w=13.*k
	drag.w=12.*k;punch.w=25.*k;twist.w=22.*k

# Share of the camera's own movement the player asked for. It never reaches the aim.
func liveliness()->float:return clampf(float(cfg.values.get("camera_motion",100))/100.,0.,1.)

func turn(diff:Vector2)->void:
	var v=cfg.values
	var rate:float=.00216*v.sensitivity*lerpf(1,v.ads_sens,maxf(aim,glass))/power
	yaw=wrapf(yaw-diff.x*rate,-PI,PI)
	pitch=clampf(pitch+diff.y*rate*(1 if v.invert else -1),-1.46,1.46)

func fire(gun:int,build:int=0,brace:float=0.)->void:
	# Up within two frames or so, then a slower settle with no swing past the mark.
	var push:=K.rifle(gun,build).kick*lerpf(1.,K.rifle(gun,build).rested_kick,brace)
	var climb:float=push*cfg.values.shake/maxf(1,sqrt(power))
	recoil.push(Spring.shove(climb,recoil.w,recoil.z))
	var hard:float=push/.052
	var lean:=1. if randf()<.5 else -1.
	punch.push(Vector3(.004*lean,.014,.050)*hard*Spring.shove(1.,punch.w,punch.z))
	twist.push(Vector3(.070,.010*lean,-.035*lean-.020)*hard*Spring.shove(1.,twist.w,twist.z))
	if last_kit.x>=0:weapon.fire()

# The trigger falls on nothing. Tells the caller whether to sound the click.
func dry()->bool:
	if weapon.pull_age<.22 or !weapon.barrel:return false
	weapon.dry()
	twist.push(Vector3(-.10,.0,.12))
	return true

# The right hand leaves the grip and throws. Called for a stone of one's own. The
# frame also notices the throw by itself where the host's counter is at hand.
func toss()->void:
	if toss_age>.9:toss_age=0.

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
	return p.eye_pos()+Shots.lift(line,Shots.rise(p.gun,rules,p.zero,p.build))

# Drift of the hands in radians. Stance, walking, a racing heart and empty lungs
# widen it; a rest or a held breath narrows it.
func tremor(dt:float,p,share:float)->Vector2:
	var speed:=Vector2(p.velocity.x,p.velocity.z).length()
	var wide:float=p.between([.0017,.0011,.0008],p.posture)*(1.+1.2*p.heart)*(1.+.3*minf(speed,5.))
	wide*=lerpf(1.,.34,p.brace)*(.2 if p.steady else 1.55 if p.breath<0. else 1.)
	if !p.glass:wide*=p.arm().sway*lerpf(1.,p.arm().rested_sway,p.brace)
	unrest=lerpf(unrest,wide,1.-exp(-dt*(9. if p.steady else 3.5)))
	lungs+=dt*TAU*(0. if p.steady else .23+.32*p.heart)
	pulse+=dt*(1.05+1.35*p.heart)
	var beat:=fposmod(pulse,1.)
	var at:=Vector2(.62*sin(time*.83)+.38*sin(time*1.91+1.3),.66*sin(lungs)+.34*sin(time*1.37+.5))*unrest
	at.y+=exp(-beat*7.)*sin(beat*18.)*.00009*(1.+3.*p.heart)*lerpf(1.,.5,p.brace)
	return at*share

# Stance between ticks. A stance set from outside a tick is taken as it is.
func posture_of(p)->float:
	var tick:=Engine.get_physics_frames()
	if tick!=post_tick:
		var n:=maxi(1,tick-post_tick)
		post_was=lerpf(post_now,p.posture,float(n-1)/n)
		post_now=p.posture;post_tick=tick
	elif p.posture!=post_now:
		post_was=p.posture;post_now=p.posture
	return lerpf(post_was,post_now,clampf(Engine.get_physics_interpolation_fraction(),0.,1.))

# The reload runs on frame time. The tick count, 60 or fewer a second, only pulls
# it straight, so the hands never move in steps.
func reload_clock(dt:float,p)->float:
	var span:float=p.arm().reload_time
	if p.reload>0.:
		var told:=clampf(1.-p.reload/span,0.,1.)
		if load_clock<=0. or absf(told-load_clock)>.22:load_clock=maxf(told,.0001)
		else:
			load_clock+=dt/span
			load_clock=clampf(load_clock+(told+.5/60./span-load_clock)*(1.-exp(-dt*5.)),.0001,1.)
	elif load_clock>0.:
		# Whatever is left of the movement is finished, quickly if it was broken off.
		load_clock+=dt/span*(1. if load_clock>.9 else 4.)
		if load_clock>=1.:load_clock=0.
	return load_clock

# Steps by distance covered, reset by the same things that reset the footsteps.
func pace(dt:float,p,planar:float)->void:
	if p.air:way=0.
	elif p.sliding<=0. and planar>=.35:
		stride=STRIDE[3] if p.posture>1.4 else STRIDE[2] if p.posture>.6 else STRIDE[1] if p.running else STRIDE[0]
		way+=planar*dt
		if way>=stride:way=fmod(way,stride);foot=1-foot
		# Ease the swing back in line with the foot after a change of stride.
		gait+=planar*dt/stride*PI
		gait+=angle_difference(gait,PI*(way/stride+foot))*(1.-exp(-dt*3.))
	gait=fposmod(gait,TAU)
	var reach:=0. if p.air or p.sliding>0. else clampf(planar*.24,0.,1.) if p.posture<1.4 else clampf(planar*.9,0.,1.)
	gait_gain=lerpf(gait_gain,reach,1.-exp(-dt*9.))

# Everything that swings on springs, for the eye and for the rifle.
func feel(dt:float,p,look:Vector3,posture:float,third:bool)->void:
	var flat:=Vector3(p.velocity.x,0.,p.velocity.z).rotated(Vector3.UP,-look.y)
	var planar:=flat.length()
	var tired:=clampf(maxf(p.heart,1.-p.energy),0.,1.)
	pace(dt,p,planar)
	calm=lerpf(calm,lerpf(1.,.05,p.brace),1.-exp(-dt*7.))
	# Landing: the harder the fall, the deeper the knees give.
	# The counter tells of every landing, also one that began and ended between frames.
	if p.landed!=landings:
		landings=p.landed
		var hit:=clampf(maxf(fall_speed,p.landing)-2.,0.,11.)
		if hit>0.:
			dip.push(-.30*hit)
			drag.push(Vector3(.02*hit,-.115*hit,.02*hit))
			twist.push(Vector3(-.20*hit,.02*hit,.09*hit))
			bank.push((.030 if foot else -.030)*hit)
		fall_speed=0.
	if p.air:fall_speed=maxf(fall_speed,-p.velocity.y)
	else:fall_speed=0.
	dip.to(0.,dt)
	# The rifle's own weight. It trails a turn, leans with it and swings back.
	heading.to(look.y,dt)
	tilt.to(look.x,dt)
	# The body leans into a strafe and into a turn. This is roll about the sight line.
	bank.to(clampf(-flat.x*.0050,-.022,.022)+Spring.soft(-heading.lag()*.05,.016),dt)
	drag.to(Vector3(clampf(-flat.x*.0070,-.030,.030),clampf(-p.velocity.y*.0050,-.030,.040) if p.air else 0.,clampf(-flat.z*.0042,-.022,.022)),dt)
	punch.to(Vector3.ZERO,dt);twist.to(Vector3.ZERO,dt)
	# Something solid close ahead pushes the muzzle down.
	probe_wait-=dt
	if probe_wait<=0. and !third:
		probe_wait=.05
		var aim_line:=-Basis.from_euler(Vector3(look.x,look.y,0.)).z
		probe.from=p.visual+Vector3.UP*height
		probe.to=probe.from+aim_line*1.25
		probe.collision_mask=1
		probe.exclude=[p.get_rid()]
		var hit:=get_world_3d().direct_space_state.intersect_ray(probe) if is_inside_tree() else {}
		wall=0. if hit.is_empty() or hit.normal.y>.6 else clampf((1.25-probe.from.distance_to(hit.position))/.70,0.,1.)
	# Blend of carries. Work with the hands comes before any of them.
	var busy:=maxf(Gun.lowered(load_clock),weapon.work)
	var free:=1.-busy
	var low:=clampf(posture,0.,1.)-ground
	var moving:=clampf(gait_gain,0.,1.)
	var run:=1. if p.running and planar>2. else 0.
	var share:={"walk":moving*(1.-run)*(1.-ground)*free,"crouch":low,"prone":ground,
		"crawl":ground*smoothstep(.15,.7,planar)*free,"sprint":run*free,"slide":(1. if p.sliding>0. else 0.)*free,
		"air":(1. if p.air else 0.)*free*(1.-run),"wall":wall*free*(1.-run)*(1.-ground*.6)}
	var at:=Vector3.ZERO
	var by:=Vector3.ZERO
	for id in share:
		if share[id]<=0.:continue
		at+=CARRY[id][0]*share[id];by+=CARRY[id][1]*share[id]
	at+=Vector3(-.010,-.030,0.)*stir;by+=Vector3(-.11,.055,.14)*stir*(.55+.45*ground)
	# Uphill the rifle comes up a little with the body, downhill it sinks.
	by.x+=clampf(p.slope,-.5,.5)*.14*moving*free
	pose_at.to(at,dt);pose_turn.to(by,dt)
	running.to(share.sprint,dt)
	# Weight shifts from side to side while the body changes stance.
	stoop.to(height,dt)
	var calm_eye:=liveliness()*(0. if third else 1.)*(1.-smoothstep(0.,.71,aim))*(1.-smoothstep(0.,LIFTED,glass))
	var step:float=gait_gain*cfg.values.bob*(1.+.5*running.x)
	var breath:=sin(lungs)*(.0011+.0095*tired)*calm
	eye_shift=Vector3(-sin(gait)*.034*step,(stoop.x-height)*.7+dip.x-cos(gait*2.)*.038*step+breath,0.)*calm_eye
	bank_roll=(bank.x-sin(gait)*.0055*step+stir*(.020+.010*ground)*sin(posture*PI))*calm_eye

func frame(dt:float,p,local:bool)->void:
	if focused!=p.pid or focus_life!=p.life:reset(p)
	var v=cfg.values
	var w:FieldRifle=p.arm()
	powers=w.powers
	var alive:bool=p.alive()
	var third:bool=(v.view==1 or !local or !alive)
	var aiming:bool=local and ads and p.reload<=0 and alive
	time+=dt
	kick=recoil.to(0.,dt)
	last_aim=aim
	aim=move_toward(aim,1 if aiming else 0,dt/w.aim_time)
	var eased:=smoothstep(0,1,aim)
	glass=move_toward(glass,1. if local and alive and p.glass else 0.,dt/GLASS_TIME)
	# They leave the eyes at once, or the rifle scope would show for a moment.
	var lifted:bool=glass>LIFTED and p.glass
	power=lerpf(power,GLASS_POWER if lifted else lerpf(1,powers[zoom],eased),1-exp(-dt*32))
	if absf(power-1)<.002:power=1
	fov=optic_fov(v.fov,power)
	scope((aim>.71 or lifted) and alive)
	sway=tremor(dt,p,maxf(eased,smoothstep(0.,1.,glass)))
	sway.y+=kick
	var look:=Vector3(pitch+sway.y,yaw+sway.x,0) if local else Vector3(p.elevation,p.facing,0)
	var posture:=posture_of(p)
	var part:float=posture-floorf(posture)
	stir=lerpf(stir,4.*part*(1.-part),1.-exp(-dt*24.))
	ground=clampf(posture-1.,0.,1.)
	height=H.between(H.EYE,posture)
	feel(dt,p,look,posture,third)
	# Roll turns about the line of sight, so it never moves the point of aim.
	look.z=bank_roll
	basis=Basis.from_euler(look)
	var eye:Vector3=p.visual+Vector3.UP*height
	position=eye+Basis(Vector3.UP,look.y)*eye_shift
	var bob:float=gait_gain*v.bob*(1-eased)
	if p.throw_wait>last_wait+.5 and local:toss()
	last_wait=p.throw_wait
	toss_age+=dt
	var loading:=reload_clock(dt,p)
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
	weapon.visible=!third and !scoped and glass<LIFTED*.6
	show_glasses(p,!third and !scoped and glass>0.)
	if !weapon.visible:
		if weapon.clip:weapon.animate(dt,loading)
		return
	var signature:=Vector4i(p.gun,p.wrap,p.suit,p.build)
	if signature!=last_kit and (!weapon.barrel or Wardrobe.ready(p.suit,p.gun,p.wrap,p.build)):
		weapon.setup(p.gun,p.wrap,p.suit,-1,p.build)
		weigh(w)
		last_kit=signature
	if held!=p.gun:
		# Another rifle comes up from below in place of the last.
		held=p.gun;weigh(p.arm())
		pose_at.x=CARRY.stow[0];pose_turn.x=CARRY.stow[1]
		pose_at.v=Vector3.ZERO;pose_turn.v=Vector3.ZERO
	weapon.planted=lerpf(weapon.planted,p.brace,1.-exp(-dt*8.))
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
	var shoulder:=Vector3(clampf(room,.235,.422),-.375,0.)*depth*down
	var rest:=Vector3(.012,.060,-.043)*down
	var still:=Transform3D(Basis.from_euler(rest),Vector3.ZERO)
	still.origin=shoulder+Vector3(0.,0.,-depth)-still.basis*Gun.EYEPIECE
	# Bring the well up toward the middle of the view for the magazine, then
	# roll the other way so the bolt handle and the working hand are in sight.
	var turn_by:=weapon.bench_rotation(loading)
	var shift:=weapon.bench_offset(loading)
	turn_by+=pose_turn.x+twist.x
	shift+=pose_at.x+drag.x+punch.x
	# Inertia: the muzzle stays behind, the stock follows and the rifle rolls.
	var behind:=Spring.soft(heading.lag()*.46,.130)
	var under:=Spring.soft((tilt.x-tilt.goal)*.42,.090)
	turn_by+=Vector3(under,behind,behind*.75-drag.x.x*2.4)
	shift+=Vector3(-behind*.14,under*.10,0.)
	# Steps, by distance. A runner swings the rifle across the chest, a crawler
	# hauls it forward one elbow at a time.
	var run:=running.x
	var haul:float=ground*gait_gain*(.7+1.6*v.bob)
	var side:=sin(gait)
	var beat:=cos(gait*2.)
	shift+=Vector3(-side*(.013+.040*run),-beat*(.009+.030*run),beat*.006*run)*bob
	turn_by+=Vector3(-beat*(.012+.070*run),side*(.010+.130*run),side*(.016+.110*run))*bob
	shift+=Vector3(-side*.016,(1.-absf(side))*-.012,-side*.016)*haul
	turn_by+=Vector3(.030*absf(side),.050*side,.085*side)*haul
	# Breath and the slow drift of arms that hold a weight. A rest takes both away.
	var alive:=calm*(1.-.7*minf(1.,gait_gain))
	shift+=Vector3(sin(time*.61)*.0012,sin(lungs-.5)*(.0022+.0065*unrest/.0035),0.)*alive
	turn_by+=Vector3(sin(lungs-.9)*.0045+sin(time*1.13)*.0018,sin(time*.73+1.)*.0032,sin(time*.47)*.0040)*alive
	# On the way to the eye the stock swings up into the shoulder in a shallow arc.
	var arc:=raised*(1.-raised)*4.
	# Down for the glasses, and aside for a throw.
	var away:=smoothstep(0.,LIFTED*.55,glass)
	var cast:=smoothstep(0.,.09,toss_age)*(1.-smoothstep(.40,THROW_TIME,toss_age))
	shift+=CARRY.stow[0]*away+CARRY.toss[0]*cast
	turn_by+=CARRY.stow[1]*away+CARRY.toss[1]*cast
	shift*=down;turn_by*=down
	# The rifle turns about the glass, so it travels straight into the scope mask.
	var orientation:=Basis.from_euler(rest+turn_by+Vector3(-.020,.0,.085)*arc)
	var eye:=shoulder+shift+Vector3(0.,-.010*arc,-depth)
	var now:=Transform3D(orientation,eye-orientation*Gun.EYEPIECE)
	weapon.transform=Transform3D(orientation.scaled(projection*SCALE),now.origin*projection*SCALE)
	throw_hand(now)
	weapon.embody(still,now)

# The arm whips over and comes back to the grip. The stone is already on its way when
# this machine hears of the throw, so there is no wind-up: the hand opens as it shows. Keys are camera space: seconds, wrist, fingers, back of the hand.
const CAST=[
	[.040,Vector3(.44,.10,-.46),Vector3(-.10,.96,.25),Vector3(.25,.20,.95)],
	[.068,Vector3(.36,.17,-.56),Vector3(-.10,.92,-.38),Vector3(.10,.42,.90)],
	[.100,Vector3(.23,.09,-.72),Vector3(-.14,.30,-.94),Vector3(.05,.95,.30)],
	[.205,Vector3(.08,-.13,-.70),Vector3(-.38,-.48,-.79),Vector3(.12,.84,-.52)],
	[.350,Vector3(.13,-.33,-.56),Vector3(-.34,-.40,-.85),Vector3(.35,.82,-.45)]]
func throw_hand(now:Transform3D)->void:
	if toss_age>=THROW_TIME:return
	var grip:Transform3D=now*weapon.hands[1].transform
	var keys:=[[0.,grip.origin,grip.basis.get_rotation_quaternion()]]
	for k in CAST:keys.append([k[0],k[1],Gun.aligned(k[2],k[3]).get_rotation_quaternion()])
	keys.append([THROW_TIME,grip.origin,grip.basis.get_rotation_quaternion()])
	var i:=0
	while i<keys.size()-2 and toss_age>=keys[i+1][0]:i+=1
	var a:Array=keys[i]
	var b:Array=keys[i+1]
	var pre:Array=keys[maxi(0,i-1)]
	var post:Array=keys[mini(keys.size()-1,i+2)]
	var span:float=b[0]-a[0]
	var t:float=(toss_age-a[0])/span
	var before:float=pre[0]-a[0] if i>0 else -span
	var after:float=post[0]-a[0] if i<keys.size()-2 else span*2.
	var at:Vector3=a[1].cubic_interpolate_in_time(b[1],pre[1],post[1],t,span,before,after)
	var q:Quaternion=a[2].slerp(b[2],smoothstep(0.,1.,t))
	var open:=smoothstep(.0,.03,toss_age)*(1.-smoothstep(.55,THROW_TIME,toss_age))
	# Fingers stay closed round the stone until the release.
	var closed:=smoothstep(.0,.03,toss_age)*(1.-smoothstep(.070,.110,toss_age))
	weapon.place(1,now.affine_inverse()*Transform3D(Basis(q),at),open*(1.-closed),closed*open)

# The glasses with both hands on them, from below the frame to the eyes.
func show_glasses(p,value:bool)->void:
	if !value:
		if optics:optics.visible=false
		return
	if !optics:
		optics=Node3D.new();add_child(optics)
		Gun.F.instance(optics,Hands.binocular()).cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if glass_suit!=p.suit:
		glass_suit=p.suit
		for i in 2:
			if glass_hands.size()<=i:
				glass_hands.append(Gun.F.instance(optics,Hands.mesh(i,p.suit)))
				glass_sleeves.append(Gun.F.instance(optics,Hands.sleeve(p.suit,i,Gun.REACH[i])))
				Gun.F.instance(glass_hands[i],Hands.glove_cover(p.suit,i))
			else:
				glass_hands[i].mesh=Hands.mesh(i,p.suit)
				glass_hands[i].get_child(0).mesh=Hands.glove_cover(p.suit,i)
				glass_sleeves[i].mesh=Hands.sleeve(p.suit,i,Gun.REACH[i])
			for part in [glass_hands[i],glass_hands[i].get_child(0),glass_sleeves[i]]:part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			glass_hands[i].set_blend_shape_value(2 if i==0 else 3,.55);glass_hands[i].set_blend_shape_value(1,.25)
	optics.visible=true
	var bounds:=get_viewport().get_visible_rect().size
	var fit:=tan(deg_to_rad(fov*.5))*(16./9.)/bounds.aspect()
	var projection:=Vector3(fit,fit,1.)
	var up:=smoothstep(.07,LIFTED*.94,glass)
	# Up in front of the face first, then back to the eyes.
	var close:=smoothstep(.50,LIFTED,glass)
	var at:=Vector3(.050*(1.-up),lerpf(-.37,-.004,up),lerpf(-.40,-.150,close))
	var tip:=Basis.from_euler(Vector3(-.85*(1.-up)+.10*sin(up*PI),.12*(1.-up),-.22*(1.-up)))
	var pose:=Transform3D(tip,at)
	optics.transform=Transform3D(tip.scaled(projection*SCALE),at*projection*SCALE)
	for i in 2:
		var s:=-1. if i==0 else 1.
		var palm:=Transform3D(Gun.aligned(Vector3(-s*.12,.70,-.70),Vector3(s*.97,.20,.05)),Vector3(s*.090,-.056,.030))
		glass_hands[i].transform=palm
		var elbow:=pose.affine_inverse()*Vector3(s*.34,-.62,-.10)
		var cuff:=palm*Vector3(0,0,.028)
		var v:=elbow-cuff
		glass_sleeves[i].transform=Transform3D(Basis(Quaternion(Vector3.UP,v.normalized())).scaled_local(Vector3(1.,clampf(v.length()/Gun.REACH[i],.8,1.4),1.)),cuff-v.normalized()*.024)
