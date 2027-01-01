class_name RifleView
extends Node3D
const F=preload("res://scripts/world/forge.gd")
const K=preload("res://resources/kit.gd")
const EYEPIECE=Vector3(0.,0.,.054)
const RADIUS=[.047,.052,.061]
static var cache:=Shelf.new()
var bolt:Node3D
var clip:MeshInstance3D
var muzzle:=Vector3(0,-.093,-1.36)
var model:int
var wrap:int
# What is fitted, and the figures of the rifle with it.
var build:int
var arm:FieldRifle=K.rifle(0)
# The bipod swings down when the rifle rests on something, 0 to 1.
var legs:MeshInstance3D
var planted:=0.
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

enum Zone { STOCK, ACTION, FORE, BARREL, SCOPE }
const SPOKES=24
# The hand, the trigger and the magazine keep their room. Behind, ahead, lowest y.
const ROOM=[[.012,-.128,-.166],[-.128,-.400,-.192]]

# How the rifle looks cut through at each of these places, as a ring of points
# around it with any hollow bridged, the way cloth pulled tight would lie. The
# scope is left out. It works for whatever is fitted, because it reads the mesh.
static func sections(body:F,places:Array,style:int)->Array:
	var cuts:=[]
	for z in places:cuts.append(PackedVector2Array())
	var p:=body.positions
	var step:float=absf(places[1]-places[0])
	var list:=body.distant if !body.distant.is_empty() else body.indices
	for i in range(0,list.size(),3):
		var t:=[p[list[i]],p[list[i+1]],p[list[i+2]]]
		var hi:=maxf(t[0].z,maxf(t[1].z,t[2].z))
		var lo:=minf(t[0].z,minf(t[1].z,t[2].z))
		if minf(t[0].y,minf(t[1].y,t[2].y))>-.060:continue
		for k in range(maxi(0,ceili((places[0]-hi)/step)),mini(places.size()-1,floori((places[0]-lo)/step))+1):
			for e in 3:
				var a:Vector3=t[e];var b:Vector3=t[(e+1)%3]
				if (a.z>places[k])==(b.z>places[k]):continue
				var q:=a.lerp(b,(places[k]-a.z)/(b.z-a.z))
				if q.y<-.060:cuts[k].append(Vector2(q.x,q.y))
	var rings:=[]
	for k in places.size():
		var low:=-1.
		for room in ROOM:
			if places[k]<room[0] and places[k]>room[1] and (style or room[0]<0.):low=room[2]
		var flat:=PackedVector2Array()
		for q:Vector2 in cuts[k]:flat.append(Vector2(q.x,maxf(q.y,low)))
		rings.append(tight(flat))
	return rings
static func tight(points:PackedVector2Array)->PackedVector2Array:
	var shell:=Geometry2D.convex_hull(points)
	var ring:=PackedVector2Array()
	if shell.size()<4:return ring
	var top:=-INF;var low:=INF
	for q in shell:top=maxf(top,q.y);low=minf(low,q.y)
	var c:=Vector2(0.,(top+low)*.5)
	for j in SPOKES:
		var d:=Vector2.from_angle(TAU*j/SPOKES)
		var far:=.004
		for i in shell.size()-1:
			var hit=Geometry2D.segment_intersects_segment(c,c+d,shell[i],shell[i+1])
			if hit!=null:far=maxf(far,c.distance_to(hit))
		ring.append(c+d*far)
	return ring

# Where the bolt, its handle and the port need to stay clear.
static func clear_of_bolt(q:Vector2,z:float)->bool:
	return z<-.318 or z>.004 or q.x<-.010 or q.y<-.134

# Burlap pulled tight over the whole length, a little uneven, before anything is
# tied to it. With it no bare metal or plastic shows between the tufts.
static func sleeve_over(f:F,g:G,rings:Array,places:Array,zone_scope:bool=false)->void:
	f.finish=F.CANVAS
	var start:=f.positions.size()
	var own:=f.indices.size()
	for k in rings.size():
		var ring:PackedVector2Array=rings[k]
		var c:=Vector2.ZERO
		for q in ring:c+=q/ring.size()
		for j in SPOKES:
			var q:Vector2=ring[j]
			var out:=(q-c).normalized()
			var fold:=.0035+.0018*sin(places[k]*71.+j*1.9)+.0012*sin(places[k]*173.-j*2.7)
			var at:=q+out*fold
			if !zone_scope and places[k]>-.05 and places[k]<.104:at.y=minf(at.y,-.1215)
			var patch:=sin(places[k]*19.+j*.55)+.6*sin(places[k]*47.-j*.9+g.skin)
			f.positions.append(Vector3(at.x,at.y,places[k]))
			f.normals.append(Vector3(out.x,out.y,0.))
			var dye:=K.tint(g.skin,1 if patch<-.4 else 2 if patch<.6 else 0)
			f.colors.append(Color(dye.darkened(.10+.12*maxf(0.,sin(places[k]*71.+j*1.9))),f.finish))
	for k in rings.size()-1:
		for j in SPOKES:
			var n:=(j+1)%SPOKES
			var mid:Vector2=(rings[k][j]+rings[k][n]+rings[k+1][j]+rings[k+1][n])*.25
			if !zone_scope and !(clear_of_bolt(mid,places[k]) and clear_of_bolt(mid,places[k+1])):continue
			var a:=start+k*SPOKES+j
			var b:=start+k*SPOKES+n
			var out:=f.normals[a]+f.normals[b]
			f.face(a,b,a+SPOKES,out);f.face(b,b+SPOKES,a+SPOKES,out)
	f.distant.append_array(f.indices.slice(own))

# A station carries a retaining cord, close-packed short tufts and a staggered
# fringe over the burlap.
static func tie(f:F,g:G,z:float,ring:PackedVector2Array,size:float,zone:int,pitch:float)->void:
	var first:=g.pos.size()
	var shade:=K.tint(g.skin,1).lerp(K.tint(g.skin,3),g.rng.randf_range(.13,.62))
	var optic:=zone==Zone.SCOPE
	var action:=zone==Zone.ACTION
	var c:=Vector2.ZERO
	var wide:=0.
	for q in ring:c+=q/ring.size()
	for q in ring:wide=maxf(wide,q.distance_to(c))
	f.finish=F.CANVAS
	for j in SPOKES:
		var a:Vector2=ring[j];var b:Vector2=ring[(j+1)%SPOKES]
		if !optic and !clear_of_bolt((a+b)*.5,z):continue
		if !optic and z>-.05 and z<.104 and maxf(a.y,b.y)>-.123:continue
		a+=(a-c).normalized()*.0055;b+=(b-c).normalized()*.0055
		var k:=f.positions.size()
		for e in 4:
			var q:Vector2=b if e>1 else a
			f.positions.append(Vector3(q.x,q.y,z+.005*sin((j+e/2)*.52)+(.0032 if e%2 else -.0032)))
			f.normals.append(Vector3(q.x-c.x,q.y-c.y,.02 if e%2 else -.02).normalized());f.colors.append(Color(shade.darkened(.12),f.finish))
		f.face(k,k+1,k+2,f.normals[k]);f.face(k+1,k+3,k+2,f.normals[k])
	var around:=10 if zone==Zone.BARREL else 13 if optic else 17
	for j in around:
		var a:=SPOKES*(j+g.rng.randf_range(-.28,.28))/around
		var i0:=posmod(floori(a),SPOKES)
		var at:Vector2=ring[i0].lerp(ring[(i0+1)%SPOKES],fposmod(a,1.))
		var flat:=(at-c).normalized()
		var out:=Vector3(flat.x,flat.y,0.)
		var tangent:=Vector3(-out.y,out.x,0.)
		if !optic and !clear_of_bolt(at,z):continue
		# The palms close round these places, so only the burlap lies there.
		if !optic and out.y<-.47 and z>-.43 and z<.03:continue
		var root:=Vector3(at.x,at.y,z)+out*.003
		var scale_len:=size*g.rng.randf_range(.85,1.1)
		var side:=1. if out.x>0. else -1.
		# Swept foliage overlaps adjacent ties along the length of the rifle.
		var forward:=Vector3.FORWARD if zone!=Zone.STOCK else Vector3.BACK
		var sweep:=(forward+out*.14+Vector3.DOWN*.27).normalized()
		if j%2==0:g.strand(14,root+Vector3.BACK*pitch*.53,Vector3.FORWARD*pitch*1.16,tangent*wide*.77,out,shade,.18,true)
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
		if !optic:
			p.y=minf(p.y,-.052)
			if p.z>-.05 and p.z<.104 and p.x>-.034 and p.x<.10:p.y=minf(p.y,-.121)
			if p.z>-.318 and p.z<.004 and p.y>-.134:p.x=minf(p.x,-.012)
			if p.z>-.43 and p.z<.03:p.y=maxf(p.y,-.205)
			p.z=minf(p.z,.371)
		g.pos[i]=p

# The outline of the scope, for the cloth and the ties on it.
static func around_scope(style:int,build:int,z:float)->PackedVector2Array:
	var glass:Vector3=Smith.glass(style,build)
	var t:=glass.x+.001
	var eye:float=RADIUS[style]
	var r:=t
	if z>-.058:r=eye
	elif z>-.116:r=lerpf(t*1.3,eye*.96,(z+.116)/.058)
	elif z>-.142:r=t*1.32
	elif z<-.234 and z>-.336:r=t*1.2
	elif z<-.404:r=lerpf(t,glass.y,smoothstep(0.,.60,(-.404-z)/(-.404-glass.z)))
	if absf(z+.198)<.022 or absf(z+.375)<.022:r=maxf(r,t*1.24)
	var ring:=PackedVector2Array()
	for j in SPOKES:ring.append(Vector2.from_angle(TAU*j/SPOKES)*r)
	return ring

static func dress_rifle(f:F,g:G,style:int,build:int)->void:
	# A bipod or hand stop sticks out through the cloth instead of under it.
	var body:F=Smith.body(style,Parts.with(build,Parts.SUPPORT,0))
	var hushed:=Parts.at(build,Parts.MUZZLE)==1
	# Up to the thread, or over all of a suppressor but its end cap. Brakes stay open.
	var limit:float=-Smith.length(style,build)+.014 if hushed else Smith.tip(style,build)+.034
	var places:=[]
	var n:=ceili((.349-limit)/.021)
	for k in n+1:places.append(lerpf(.349,limit,k/float(n)))
	var rings:=sections(body,places,style)
	for k in rings.size():
		if rings[k].is_empty():rings[k]=rings[k-1] if k else tight(PackedVector2Array([Vector2(-.02,-.12),Vector2(.02,-.12),Vector2(.02,-.26),Vector2(-.02,-.26)]))
	sleeve_over(f,g,rings,places)
	# The grip gets a close binding of its own, thin enough for the hand.
	var palm:=[]
	var girth:=[]
	for j in 9:
		var t:=.10+j*.108
		palm.append(Vector3(0,-.148-.137*t,-.137+.052*t+.011*sin(t*PI)))
		girth.append(Vector2(.0285+.0012*sin(j*2.1),[.0385,.0375,.0400][style]+.0010*sin(j*1.7)))
	f.finish=F.CANVAS
	if style:f.sweep(palm,girth,K.tint(g.skin,1).darkened(.12),2.6,20)
	var fore:float=[-.785,-.802,-.852][style]
	var z:=.338
	while z>limit+.004:
		var zone:=Zone.STOCK if z>.03 else Zone.ACTION if z>-.395 else Zone.FORE if z>fore else Zone.BARREL
		var pitch:float=[.047,.045,.045,.050][zone]
		var k:=clampi(roundi((.349-z)/(.349-limit)*n),0,n)
		tie(f,g,places[k],rings[k],[[.119,.118,.13][style],.078,.111,.118][zone],zone,pitch)
		z-=pitch
	for i in g.pos.size():g.pos[i].z=maxf(g.pos[i].z,limit)
	# The scope wears its own sleeve. It stops short of both lenses, and the dials
	# stand clear of it.
	var front:float=Smith.glass(style,build).z+.020
	var first:=g.pos.size()
	places=[];rings=[]
	n=ceili((.012-front)/.016)
	for j in n+1:
		places.append(lerpf(.012,front,j/float(n)));rings.append(around_scope(style,build,places[-1]))
	sleeve_over(f,g,rings,places,true)
	z=.004
	while z>front+.010:
		if z<-.246 and z>-.324:z-=.018;continue
		tie(f,g,z,around_scope(style,build,z),.073 if z>-.11 else .068 if z>-.44 else .088,Zone.SCOPE,.036)
		z-=.036
	for i in range(first,g.pos.size()):g.pos[i].z=clampf(g.pos[i].z,front-.006,.021)

static func make_model(style:int,skin:int,build:int=0)->Mesh:
	build=Parts.with(build,Parts.MAGAZINE,0)
	var key:=(build*4+style)*1000+skin
	if cache.has(key):return cache.fetch(key)
	var base:F=Smith.body(style,build)
	var f:=F.new()
	f.positions=base.positions.duplicate();f.normals=base.normals.duplicate()
	f.colors=base.colors.duplicate();f.indices=base.indices.duplicate()
	f.distant=base.distant.duplicate()
	if skin>=K.BARE:
		return cache.keep(key,f.bake(F.fabric()))
	Smith.tint(f,skin)
	var g:=G.new(skin,style+50)
	dress_rifle(f,g,style,build)
	return cache.keep(key,g.finish(f.bake(F.fabric(K.plain(skin)))))

func setup(i:int,skin:int,sleeve:int=-1,wearer:int=-1,fitted:int=0)->void:
	model=i;wrap=skin;build=fitted
	arm=K.rifle(i,fitted)
	muzzle.z=-Smith.length(i,fitted)
	if !barrel:
		muzzle_light=OmniLight3D.new()
		muzzle_light.light_color=Color("ffbe62")
		muzzle_light.omni_range=.93 if sleeve>=0 else 3.4
		muzzle_light.light_energy=0;muzzle_light.visible=false
		add_child(muzzle_light)
		barrel=F.instance(self,make_model(i,skin,fitted))
		bolt=Node3D.new();bolt.position=Vector3(0,-.096,-.125);add_child(bolt)
		F.instance(bolt,Smith.bolt(i,skin))
		clip=F.instance(self,Smith.magazine(i,skin,Parts.at(fitted,Parts.MAGAZINE)),MAGAZINE)
		casing=F.instance(self,shell());casing.visible=false
		spent=F.instance(self,Smith.magazine(i,skin,Parts.at(fitted,Parts.MAGAZINE)),MAGAZINE);spent.visible=false
	else:
		barrel.mesh=make_model(i,skin,fitted)
		bolt.get_child(0).mesh=Smith.bolt(i,skin)
		clip.mesh=Smith.magazine(i,skin,Parts.at(fitted,Parts.MAGAZINE));spent.mesh=clip.mesh
	muzzle_light.position=muzzle+Vector3.FORWARD*.04
	var forked:=Parts.at(fitted,Parts.SUPPORT)==1
	if forked:
		if !legs:legs=F.instance(self,Smith.legs(i,skin))
		else:legs.mesh=Smith.legs(i,skin)
		legs.position=Smith.PERCH[i]+Vector3.DOWN*.020
	if legs:legs.visible=forked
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
	if sleeve>=0 and legs:legs.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if sleeve>=0:
		for obj in [barrel,bolt.get_child(0),clip,casing,spent]+hands+glove_covers+sleeves:obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	animate(0.,0.)

static func shell()->Mesh:
	if !cache.has("shell"):
		var f:=F.new()
		f.finish=F.STEEL
		f.lathe([Vector2(.046,.0118),Vector2(.043,.0118),Vector2(.041,.0100),Vector2(.038,.0116),Vector2(-.020,.0110),Vector2(-.030,.0076),Vector2(-.044,.0076)],Vector2.ZERO,Smith.BRASS,14)
		cache.keep("shell",f.bake(F.fabric()))
	return cache.fetch("shell")

func fire()->void:
	report_age=0;pull_age=0.
	muzzle_light.visible=arm.flash>0.
	muzzle_light.light_energy=3.6*arm.flash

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
	if legs and legs.visible:legs.rotation.x=-1.42*smoothstep(0.,1.,planted)
	if muzzle_light.visible:
		muzzle_light.light_energy=3.6*arm.flash*exp(-report_age*61)
		muzzle_light.visible=report_age<.068
	var beat:=report_age/arm.cycle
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
	var flight:=(beat-.18-.62*.375)*arm.cycle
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
	var since:=(loading-.163)*arm.reload_time
	spent.visible=open_reload and since>=0. and since<.62 and loading<.6
	if !spent.visible:return
	var tip:=maxf(0.,since-.13)
	var down:=basis.orthonormalized().inverse()*Vector3.DOWN
	var way:=Vector3.DOWN.lerp(down,smoothstep(.08,.30,since))
	spent.transform=Transform3D(Basis(Vector3.RIGHT,-2.6*tip)*Basis(Vector3.BACK,1.5*tip),MAGAZINE+way*(.35*since+4.9*since*since)+Vector3(.10,0.,.06)*tip)
