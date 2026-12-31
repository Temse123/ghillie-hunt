class_name RifleView
extends Node3D
const F=preload("res://scripts/world/forge.gd")
const K=preload("res://resources/kit.gd")
const EYEPIECE=Vector3(0.,0.,.054)
const RADIUS=[.047,.052,.061]
static var cache:Dictionary={}
var bolt:Node3D
var clip:MeshInstance3D
var muzzle:=Vector3(0,-.093,-1.36)
var model:int
var wrap:int
var report_age:float=10
var barrel:MeshInstance3D
# How busy the right hand is with the bolt, for the first-person framing.
var work:=0.
var stroke_phase:=Vector2.ZERO
var stroke_time:=0.
var release_kick:=0.
var seat_kick:=0.
var lock_kick:=0.
var open_reload:=false
var hands:Array[MeshInstance3D]=[]
var glove_covers:Array[MeshInstance3D]=[]
var sleeves:Array[MeshInstance3D]=[]
var casing:MeshInstance3D
var muzzle_light:OmniLight3D
# The emptied magazine that drops out of the well by itself.
var spent:MeshInstance3D
# Finger on the trigger, 0 to 1, pressed by a shot or a dry pull.
var squeeze:=0.
var pull_age:=10.
# First person only: where the shoulders hold the elbows, in the rifle's own space.
var body:=Transform3D.IDENTITY
var embodied:=false

const G=preload("res://scripts/world/ghillie.gd")
const Smith=preload("res://scripts/combat/smith.gd")
const Hands=preload("res://scripts/combat/hands.gd")
const ELBOWS=[Vector3(-.322,-.366,.037),Vector3(.239,-.36,.241)]
const REACH=[.46,.38]
const MAGAZINE=Vector3(0,-.2,-.296)
const FOREND=[-.189,-.183,-.191]
const WELL=[-.262,-.296,-.320]
const KNOB=Vector3(.112,-.047,.012)

# Thin cords carry the same jute and sprigs as the jacket. Leaving the
# spaces between the turns open preserves the hard surface beneath them.
static func loop_point(a:float,z:float,y:float,rx:float,ry:float,power:float)->Vector3:
	var c:=cos(a)
	var s:=sin(a)
	return Vector3(rx*signf(c)*pow(absf(c),power),y+ry*signf(s)*pow(absf(s),power),z)

enum Zone { STOCK, ACTION, FORE, BARREL, SCOPE }

# A station carries a retaining cord, open diamond mesh, close-packed short
# tufts and a staggered fringe. The porous net lets the finish show through.
static func tie(f:F,g:G,z:float,y:float,rx:float,ry:float,size:float,zone:int,power:float,pitch:float)->void:
	var first:=g.pos.size()
	var shade:=K.tint(g.skin,1).lerp(K.tint(g.skin,3),g.rng.randf_range(.13,.62))
	f.finish=F.CANVAS
	var axis:=g.rng.randf_range(0.,TAU)
	var line:=[]
	for j in 17:
		var a:=TAU*j/16.
		line.append(loop_point(a,z+.006*cos(a+axis),y,rx,ry,power))
	f.sweep(line,[Vector2(.0018,.0022)],shade,2.,5,Vector3.BACK)
	var optic:=zone==Zone.SCOPE
	var action:=zone==Zone.ACTION
	var around:=10 if zone==Zone.BARREL else 13 if optic else 16
	for j in around:
		var a:=TAU*(j+g.rng.randf_range(-.28,.28))/around
		var out:=Vector3(cos(a),sin(a),0.)
		var tangent:=Vector3(-out.y,out.x,0.)
		if action and (out.y<-.47 or (z>-.31 and out.x>.34)):continue
		var root:=loop_point(a,z+.006*cos(a+axis),y,rx,ry,power)
		var scale_len:=size*g.rng.randf_range(.85,1.1)
		var side:=1. if out.x>0. else -1.
		if j%2==0:
			g.strand(14,root+Vector3.BACK*pitch*.53,Vector3.FORWARD*pitch*1.16,tangent*maxf(rx,ry)*.77,out,shade,.18,true)
		# Swept foliage overlaps adjacent ties along the length of the rifle.
		var forward:=Vector3.FORWARD if zone!=Zone.STOCK else Vector3.BACK
		var sweep:=(forward+out*.14+Vector3.DOWN*.27).normalized()
		g.knot(root,out,tangent,sweep,scale_len*.74,true)
		var loose:=root+Vector3.BACK*g.rng.randf_range(-.37,.37)*pitch
		var hang:=Vector3.DOWN*.85+out*.20+forward*g.rng.randf_range(.15,.78)
		if out.y>.35:
			hang=Vector3(side*.97,-.67,-.42)
			scale_len*=.87
		elif out.y<-.52:scale_len*=.74
		g.knot(loose,out,Vector3.BACK,hang,scale_len,true)
		if absf(out.x)>.42 and j%2==0:
			g.sprig(root,out,Vector3.BACK,scale_len*.99,true)
	for i in range(first,g.pos.size()):
		var p:=g.pos[i]
		if optic:
			p.z=clampf(p.z,-.628,.021)
		else:
			p.y=minf(p.y,-.052)
			if action:
				p.y=maxf(p.y,-.181)
				if p.z>-.31:p.x=minf(p.x,.034)
			if zone==Zone.STOCK:p.z=minf(p.z,.371)
		g.pos[i]=p

# Follow the changing cross-section of each stock and handguard, retaining
# enough overlap for the sparser distance mesh to keep the silhouette.
static func wrap_span(f:F,g:G,zone:int,start:Vector4,end:Vector4,count:int,length:float,power:float=1.)->void:
	var pitch:=absf(end.x-start.x)/count
	for j in count:
		var section:=start.lerp(end,(j+.5)/count)
		tie(f,g,section.x,section.y,section.z,section.w,length,zone,power,pitch)

static func dress_rifle(f:F,g:G,style:int)->void:
	match style:
		0:
			wrap_span(f,g,Zone.STOCK,Vector4(.352,-.186,.031,.083),Vector4(.015,-.158,.026,.043),7,.119,.78)
		1:
			wrap_span(f,g,Zone.STOCK,Vector4(.337,-.181,.023,.085),Vector4(.032,-.148,.021,.035),7,.118,.72)
		2:
			wrap_span(f,g,Zone.STOCK,Vector4(.345,-.180,.032,.093),Vector4(.025,-.157,.026,.042),7,.13,.67)
	var width:float=[.035,.038,.042][style]
	wrap_span(f,g,Zone.ACTION,Vector4(.023,-.124,width,.056),Vector4(-.399,-.122,width,.055),9,.074,.76)
	var start:Vector4=[Vector4(-.387,-.127,.036,.063),Vector4(-.387,-.122,.040,.061),Vector4(-.387,-.129,.044,.064)][style]
	var end:Vector4=[Vector4(-.747,-.118,.028,.053),Vector4(-.78,-.12,.039,.059),Vector4(-.842,-.12,.042,.061)][style]
	wrap_span(f,g,Zone.FORE,start,end,8,.111,.71)
	var tube:float=[.019,.023,.030][style]
	var first:=g.pos.size()
	var limit:float=[-1.255,-1.185,-1.47][style]
	wrap_span(f,g,Zone.BARREL,Vector4(end.x,Smith.BORE,tube,tube),Vector4(limit,Smith.BORE,tube-.002,tube-.002),[10,9,13][style],.125)
	for i in range(first,g.pos.size()):g.pos[i].z=maxf(g.pos[i].z,limit)
	# The ocular, centre tube and bell have different radii. Keep the
	# windage knobs exposed and stop the wrap before either lens.
	var front:float=Smith.OBJECTIVE[style]+.002
	var rear:float=RADIUS[style]+.002
	var t:float=Smith.TUBE[style]+.003
	wrap_span(f,g,Zone.SCOPE,Vector4(.009,0.,rear,rear),Vector4(-.109,0.,t*1.27,t*1.27),3,.073)
	wrap_span(f,g,Zone.SCOPE,Vector4(-.125,0.,t*1.16,t*1.16),Vector4(-.242,0.,t,t),3,.067)
	wrap_span(f,g,Zone.SCOPE,Vector4(-.328,0.,t,t),Vector4(-.42,0.,t,t),2,.079)
	wrap_span(f,g,Zone.SCOPE,Vector4(-.42,0.,t,t),Vector4(-.52,0.,front,front),3,.087)
	wrap_span(f,g,Zone.SCOPE,Vector4(-.52,0.,front,front),Vector4(-.615,0.,front,front),3,.091)

static func make_model(style:int,skin:int)->Mesh:
	var key:=style*100+skin
	if cache.has(key):return cache[key]
	var base:F=Smith.body(style)
	var f:=F.new()
	f.positions=base.positions.duplicate();f.normals=base.normals.duplicate()
	f.colors=base.colors.duplicate();f.indices=base.indices.duplicate()
	f.distant=base.distant.duplicate()
	f.dye(skin,true)
	var own:=f.indices.size()
	var g:=G.new(skin,style+50)
	dress_rifle(f,g,style)
	f.distant.append_array(f.indices.slice(own))
	cache[key]=g.finish(f.bake(F.fabric(K.plain(skin))))
	return cache[key]

func setup(i:int,skin:int,sleeve:int=-1,wearer:int=-1)->void:
	model=i;wrap=skin
	muzzle.z=-Smith.LENGTH[i]
	if !barrel:
		muzzle_light=OmniLight3D.new()
		muzzle_light.light_color=Color("ffbe62")
		muzzle_light.omni_range=.93 if sleeve>=0 else 3.4
		muzzle_light.light_energy=0;muzzle_light.visible=false
		add_child(muzzle_light)
		barrel=F.instance(self,make_model(i,skin))
		bolt=Node3D.new();bolt.position=Vector3(0,-.096,-.125);add_child(bolt)
		F.instance(bolt,Smith.bolt(i,skin))
		clip=F.instance(self,Smith.magazine(i,skin),MAGAZINE)
		casing=F.instance(self,shell());casing.visible=false
		spent=F.instance(self,Smith.magazine(i,skin),MAGAZINE);spent.visible=false
	else:
		barrel.mesh=make_model(i,skin)
		bolt.get_child(0).mesh=Smith.bolt(i,skin)
		clip.mesh=Smith.magazine(i,skin);spent.mesh=clip.mesh
	muzzle_light.position=muzzle+Vector3.FORWARD*.04
	var suit:=maxi(sleeve,wearer)
	if suit>=0:
		for j in 2:
			var cover:=Hands.glove_cover(suit,j)
			if hands.size()<=j:
				hands.append(F.instance(self,Hands.mesh(j,suit)))
				glove_covers.append(F.instance(hands[j],cover))
			else:
				hands[j].mesh=Hands.mesh(j,suit)
				glove_covers[j].mesh=cover
			if sleeve<0:continue
			var arm:=Hands.sleeve(suit,j,REACH[j])
			if sleeves.size()<=j:sleeves.append(F.instance(self,arm))
			else:sleeves[j].mesh=arm
	for h in hands+sleeves:h.visible=suit>=0
	if sleeve>=0:
		for obj in [barrel,bolt.get_child(0),clip,casing,spent]+hands+glove_covers+sleeves:obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	animate(0.,0.)

static func shell()->Mesh:
	if !cache.has("shell"):
		var f:=F.new()
		f.finish=F.STEEL
		f.lathe([Vector2(.046,.0118),Vector2(.043,.0118),Vector2(.041,.0100),Vector2(.038,.0116),Vector2(-.020,.0110),Vector2(-.030,.0076),Vector2(-.044,.0076)],Vector2.ZERO,Smith.BRASS,14)
		cache["shell"]=f.bake(F.fabric())
	return cache["shell"]

func fire()->void:
	report_age=0;pull_age=0.
	muzzle_light.visible=true
	muzzle_light.light_energy=3.6

# The finger pulls and nothing happens.
func dry()->void:pull_age=0.

# Pivot into the reload, settle on the shoulder after the lock.
static func lowered(load:float)->float:
	return smoothstep(0.,.135,load)*(1.-smoothstep(.902,1.,load))

static func pulse(t:float,start:float,peak:float,end:float)->float:
	return smoothstep(start,peak,t)*(1.-smoothstep(peak,end,t))

# The handle breaks free before the long pull. A short hold at the
# rear separates extraction from the quicker push and cam-down.
static func stroke(t:float)->Vector2:
	var lift:=smoothstep(.0,.19,t)*(1.-smoothstep(.785,.962,t))
	var pull:=smoothstep(.16,.446,t)*(1.-smoothstep(.545,.802,t))
	return Vector2(lift,pull)

# Shared offsets for both perspectives, independent of the aiming camera.
func handling_rotation(loading:float)->Vector3:
	var shift:=lowered(loading)*(1.-smoothstep(.674,.794,loading))
	var pull:=stroke_phase.y*work
	return Vector3(.30,.36,-.66)*shift+Vector3(.051,.095,.15)*work+Vector3(
		-.052*release_kick+.062*seat_kick+.036*pull-.022*lock_kick,
		.032*release_kick-.02*seat_kick+.04*pull,
		-.081*release_kick+.065*seat_kick+.107*stroke_phase.x*work-.07*lock_kick)

func handling_offset(loading:float)->Vector3:
	var shift:=lowered(loading)*(1.-smoothstep(.674,.794,loading))
	return Vector3(-.10,.135,-.10)*shift+Vector3(-.115,.074,-.081)*work+Vector3(
		-.012*release_kick-.015*stroke_phase.x*work,
		-.021*release_kick+.016*seat_kick-.009*lock_kick,
		.028*stroke_phase.y*work-.016*seat_kick+.009*lock_kick)

# The same work as the player sees it. With rounds left the rifle rolls over to
# show its well. Run empty, the muzzle climbs and a quick turn of the wrists
# throws the old magazine clear to the left, with the breech open all the while. For the bolt
# the rifle cants to the left, so the handle and the open action are in sight.
func bench_rotation(loading:float)->Vector3:
	var shift:=lowered(loading)*(1.-smoothstep(.674,.794,loading))
	var pull:=stroke_phase.y*work
	var turn:=Vector3(.30,.36,-.66)*shift
	if open_reload:
		turn=Vector3(.46,.20,-.46)*shift+Vector3(.06,.08,-.26)*pulse(loading,.105,.190,.315)
		turn+=Vector3(.05,.05,-.10)*pulse(loading,.50,.60,.70)
	else:turn+=Vector3(-.03,.05,-.09)*pulse(loading,.27,.40,.56)
	return turn+Vector3(.075,-.10,.33-.27*smoothstep(.04,.16,loading)*(1.-smoothstep(.60,.72,loading)))*work+Vector3(
		-.052*release_kick+.075*seat_kick+.050*pull-.034*lock_kick,
		.032*release_kick-.02*seat_kick-.030*pull,
		-.081*release_kick+.065*seat_kick+.085*stroke_phase.x*work-.085*lock_kick)

func bench_offset(loading:float)->Vector3:
	var shift:=lowered(loading)*(1.-smoothstep(.674,.794,loading))
	var place_at:=Vector3(-.10,.135,-.10)*shift
	if open_reload:place_at=Vector3(-.075,.110,-.075)*shift+Vector3(.0,.022,.0)*pulse(loading,.105,.172,.285)
	return place_at+Vector3(-.150,.085,-.085)*work+Vector3(
		-.012*release_kick-.010*stroke_phase.x*work,
		-.021*release_kick+.022*seat_kick-.012*lock_kick,
		.034*stroke_phase.y*work-.016*seat_kick-.012*lock_kick)

static func aligned(fingers:Vector3,back:Vector3)->Basis:
	var z:=-fingers.normalized()
	var x:=back.cross(z).normalized()
	return Basis(x,z.cross(x),z)

func hold_fore()->Transform3D:
	return Transform3D(aligned(Vector3(.76,.10,-.64),Vector3(.10,-1,0)),Vector3(-.062,FOREND[model]-.018,-.376))
func hold_grip()->Transform3D:
	return Transform3D(aligned(Vector3(-.06,-.16,-1),Vector3(1,.10,-.05)),Vector3(.050,-.196,-.052))
func hold_magazine()->Transform3D:
	return Transform3D(aligned(Vector3(.66,.10,-.74),Vector3(.10,-1,0)),Vector3(-.058,WELL[model]-.018,-.232))
func hold_knob()->Transform3D:
	# Keep the pads closed around the same point while the wrist turns.
	var shove:=smoothstep(.50,.56,stroke_time)*(1.-smoothstep(.93,1.,stroke_time))
	var wrist_turn:=Basis(Vector3.BACK,.34*bolt.rotation.z)*Basis(Vector3.RIGHT,.20*stroke_phase.y-.16*shove)*Basis(Vector3.UP,.14*stroke_phase.y-.10*shove)
	var b:=wrist_turn*aligned(Vector3(-.57,.39,-.73),Vector3(.46,.84,.03))
	return Transform3D(b,bolt.transform*KNOB-b*Vector3(-.004,-.032,-.112))

# Carry the magazine in its own frame. It must enter and leave the
# well vertically. Only the free part of the path sweeps out to the side.
# With rounds left the old magazine goes down to the pouch and a full one comes
# back. Run empty, the old one falls and the hand is already on its way.
func left_at(t:float,empty:bool=false)->Array:
	var rest:=hold_fore()
	if t<=0. or t>=.806:return [rest,0.,0.,0.]
	var mag:=hold_magazine()
	if t<.142 or t>.683:
		var v:=smoothstep(.009,.139,t) if t<.142 else 1.-smoothstep(.683,.806,t)
		var arc:=4.*v*(1.-v)
		var palm:=rest.interpolate_with(mag,v)
		palm.origin+=Vector3(-.053,-.052,.007)*arc
		palm.basis=Basis(Vector3.FORWARD,.24*arc)*palm.basis
		var grip:=smoothstep(.58,1.,v)
		return [palm,.80*arc*(1.-grip),grip,.0]
	var flick:=pulse(t,.426,.508,.577)
	var path:Vector3
	var side:float
	if empty:
		var drop:=smoothstep(.168,.250,t)*(1.-smoothstep(.580,.659,t))
		side=smoothstep(.172,.352,t)*(1.-smoothstep(.402,.584,t))
		path=Vector3(0.,-.139*drop,0.)+Vector3(-.150,-.400,.235)*side
		path+=Vector3(-.085,.020,.020)*pulse(t,.163,.212,.330)
	else:
		var drop:=smoothstep(.159,.262,t)*(1.-smoothstep(.578,.663,t))
		side=smoothstep(.206,.384,t)*(1.-smoothstep(.416,.590,t))
		path=Vector3(0.,-.139*drop,0.)+Vector3(-.160,-.400,.265)*side
	path+=Vector3(-.058,.033,-.037)*flick
	var turn:=Basis(Vector3.BACK,.68*side-.16*flick)*Basis(Vector3.RIGHT,.53*side+.16*flick)*Basis(Vector3.UP,.31*flick)
	var carrier:=Transform3D(turn,MAGAZINE+path)
	var fingers:=carrier*Transform3D(mag.basis,mag.origin-MAGAZINE)
	# The thumb and fingers let go at the catch and close on the full magazine.
	if empty:
		var free:=smoothstep(.158,.190,t)*(1.-smoothstep(.350,.405,t))
		return [fingers,free*.62,1.-free*.92,free*.30]
	var exchange:=pulse(t,.350,.395,.440)
	return [fingers,exchange*.39,1.-exchange*.48,0.]

func place(i:int,at:Transform3D,open:float=0.,hold:float=0.,third:float=0.,fourth:float=0.)->void:
	hands[i].transform=at
	hands[i].set_blend_shape_value(0,open);hands[i].set_blend_shape_value(1,hold)
	hands[i].set_blend_shape_value(2,third)
	if i==1:hands[i].set_blend_shape_value(3,fourth)
	if !embodied:sleeve(i)

# The elbow hangs from the shoulder and follows the hand part of the way, so the
# arm swings as the rifle turns instead of being nailed to it.
func sleeve(i:int)->void:
	if i>=sleeves.size():return
	var at:=hands[i].transform
	var home:Vector3=(hold_fore() if i==0 else hold_grip()).origin
	var elbow:Vector3
	if embodied:
		var fixed:Vector3=body*ELBOWS[i]
		elbow=fixed+(at.origin-body*home)*(Vector3(.45,.35,.45) if i==0 else Vector3(.62,.52,.42))
	else:
		elbow=ELBOWS[i]+(at.origin-home)*Vector3(.35,.35,.45)
		if i==1:elbow+=Vector3(.102,.067,.077)*work
	# Join the sleeve to the glove cuff as the wrist rotates.
	var cuff:=at*Vector3(0,0,.028)
	var v:=elbow-cuff
	var stretch:=clampf(v.length()/REACH[i],.82,1.35)
	sleeves[i].transform=Transform3D(Basis(Quaternion(Vector3.UP,v.normalized())).scaled_local(Vector3(1,stretch,1)),cuff-v.normalized()*.024)

# Hang both arms from a body that stays put while the rifle moves. still is where
# the rifle would be at rest and now where it is, both in the same space.
func embody(still:Transform3D,now:Transform3D)->void:
	body=now.affine_inverse()*still
	embodied=true
	for i in hands.size():sleeve(i)

func wrist(i:int)->Vector3:return hands[i].position
# Let the body borrow a hand, for example to push off the ground.
func reach(i:int,at:Vector3,turn:Basis,weight:float)->void:
	place(i,Transform3D(Basis(hands[i].quaternion.slerp(turn.get_rotation_quaternion(),weight)),at),weight*.8)

func animate(dt:float,loading:float)->void:
	report_age+=dt
	if muzzle_light.visible:
		muzzle_light.light_energy=3.6*exp(-report_age*61)
		muzzle_light.visible=report_age<.068
	var beat:=report_age/float(K.rifles[model].cycle)
	# Reloading straight after a shot keeps the breech open until the new
	# magazine seats. Do not push an empty bolt forward and cycle it twice.
	if loading<=0.:open_reload=false
	elif beat<.42 and loading<.3:open_reload=true
	var phase:=clampf((beat-.18)/.62,0.,1.)
	var grab:=smoothstep(.039,.177,beat)*(1.-smoothstep(.786,.966,beat))
	if open_reload:
		phase=minf(phase,.49)
		grab=smoothstep(.039,.177,beat)*(1.-smoothstep(.474,.64,beat))
	if loading>.69:
		phase=.49+.51*smoothstep(.797,.946,loading) if open_reload else clampf((loading-.779)/.17,0.,1.)
		grab=smoothstep(.707,.779,loading)*(1.-smoothstep(.944,.997,loading))
	stroke_time=phase
	stroke_phase=stroke(phase)
	release_kick=pulse(loading,.155,.233,.345)
	seat_kick=pulse(loading,.622,.664,.725)
	lock_kick=pulse(phase,.825,.961,1.)*grab
	work=grab
	bolt.rotation.z=1.16*stroke_phase.x
	bolt.position.z=-.125+.137*stroke_phase.y
	# The spent case leaves the port as the bolt reaches the rear.
	var flight:=(beat-.18-.62*.375)*float(K.rifles[model].cycle)
	casing.visible=flight>0. and flight<.34 and beat<1.
	if casing.visible:
		casing.position=Vector3(.03+1.35*flight,-.075+.95*flight-4.6*flight*flight,-.215+.55*flight)
		casing.rotation=Vector3(flight*9.,flight*17.,0)
	pull_age+=dt
	squeeze=smoothstep(0.,.030,pull_age)*(1.-smoothstep(.070,.190,pull_age))
	clip.visible=loading<.163 or loading>.398 if open_reload else loading<.382 or loading>.410
	drop_magazine(loading)
	clip.transform=Transform3D(Basis.IDENTITY,MAGAZINE)
	if hands.is_empty():return
	var left:=left_at(clampf(loading,0.,1.),open_reload)
	var hand:Transform3D=left[0]
	place(0,hand,left[1],left[2],left[3])
	if loading>.159 and loading<.663:clip.transform=hand*hold_magazine().affine_inverse()*clip.transform
	var palm:=hold_grip().interpolate_with(hold_knob(),grab)
	var arc:=4.*grab*(1.-grab)
	var returning:=phase>.45
	palm.origin+=(Vector3(.054,-.006,.033) if returning else Vector3(.055,.025,.014))*arc
	palm.basis=Basis(Vector3.UP,-.24*arc)*palm.basis
	var closed:=smoothstep(.58,1.,grab)
	# Hooked fingers pull. The hand then loosens and rides the bolt home.
	var ride:=smoothstep(.46,.56,phase)*(1.-smoothstep(.80,.93,phase))*closed*.75
	place(1,palm,.85*arc*(1.-closed),closed-ride,squeeze*(1.-grab)*(1.-arc),ride)

# It slides down the well, then gravity takes it and it tips over.
func drop_magazine(loading:float)->void:
	var since:=(loading-.163)*float(K.rifles[model].reload_time)
	spent.visible=open_reload and since>=0. and since<.62 and loading<.6
	if !spent.visible:return
	var tip:=maxf(0.,since-.13)
	var down:=basis.orthonormalized().inverse()*Vector3.DOWN
	var way:=Vector3.DOWN.lerp(down,smoothstep(.08,.30,since))
	spent.transform=Transform3D(Basis(Vector3.RIGHT,-2.6*tip)*Basis(Vector3.BACK,1.5*tip),MAGAZINE+way*(.35*since+4.9*since*since)+Vector3(.10,0.,.06)*tip)
