class_name ScoutBody
extends Node3D
# The hunter others see. gait.gd moves the feet and hips. This builds the back,
# neck, arms and rifle on top, and lets the suit swing behind.
const F=preload("res://scripts/world/forge.gd")
const Tailor=preload("res://scripts/movement/tailor.gd")
const Gun=preload("res://scripts/combat/rifle.gd")
const Gait=preload("res://scripts/movement/gait.gd")
const PARTS=["body","hood","arm_l","fore_l","arm_r","fore_r","leg_l","shin_l","leg_r","shin_r","hips"]
const PARENT=[-1,0,0,2,0,4,10,6,10,8,0]
# Parents come first when the bones of a falling body are made.
const ORDER=[0,1,2,3,4,5,10,6,7,8,9]
const LENGTH=[.45,.33,.32,.34,.32,.34,.44,.435,.44,.435,.225]
# Kilograms of each part with clothing and gear, about 80 in all.
const WEIGHT=[21.,7.,3.6,2.6,3.6,2.6,8.4,5.4,8.4,5.4,12.]
# How far each joint gives, in degrees: swing, then twist.
const GIVE=[Vector2.ZERO,Vector2(38,30),Vector2(62,35),Vector2(48,25),Vector2(62,35),Vector2(48,25),Vector2(52,18),Vector2.ZERO,Vector2(52,18),Vector2.ZERO,Vector2(30,18)]
const DAMP=.12
const TURN_DAMP=2.4
# Push of a hit in newton seconds: Alder, Merlin, Cairn.
const PUNCH=[15.,20.,29.]
const WIDTH=[.52,.38,.155,.145,.155,.145,.216,.169,.216,.169,.44]
# How hard each rifle comes back into the shoulder.
const SHOVE=[.8,1.,1.4]
static var shared:=Shelf.new()
var limbs:Array[MeshInstance3D]=[]
var footwear:Array[MeshInstance3D]=[]
var gun_view:=Gun.new()
var glasses:MeshInstance3D
var gait:=Gait.new()
# The hunter inside. Without one the body still stands, walks and aims, but it
# cannot know about binoculars, a rested rifle, a throw or a tired heart.
var wearer=null
var style:int=-1
var phase:float:
	get:return gait.phase
	set(v):gait.phase=v
var stage:float=0
var stage_rate:float=0
var low:float=0
var crawl:float=0
var shouldered:=0.
var alert:=0.
var ease_down:=0.
var sprint:=0.
var peer:=0.
var rested:=0.
var lungs:=0.
var strain:=0.
var thrown:=9.
var last_wait:=0.
var last_landed:=-1
var was_air:=false
var plunge:=0.
var saved:=0.
var saved_plunge:=0.
var heft:=Vector3.ZERO
var heft_rate:=Vector3.ZERO
# Where each part was, how fast it moves, and how the loose strands trail it.
var track:=PackedVector3Array()
var pace:=PackedVector3Array()
var trail:=PackedVector3Array()
var trail_rate:=PackedVector3Array()
var shown:=PackedVector3Array()
var begun:=false

func setup(skin:int,rifle:int,wrap:int,build:int=0)->void:
	if !limbs.size():
		for j in PARTS.size():limbs.append(F.instance(self,piece(j,skin)))
		for j in 2:footwear.append(F.instance(self,Tailor.boot(skin)))
		add_child(gun_view)
		for list:PackedVector3Array in [track,pace,trail,trail_rate,shown]:list.resize(PARTS.size())
	elif style!=skin:
		for j in PARTS.size():limbs[j].mesh=piece(j,skin)
		for boot in footwear:boot.mesh=Tailor.boot(skin)
	style=skin
	gun_view.setup(rifle,wrap,-1,skin,build)

static func piece(j:int,skin:int)->Mesh:
	var id:=skin*100+j
	if shared.has(id):return shared.fetch(id)
	return shared.keep(id,Tailor.piece(j,skin))

# Lay a limb between two joints. It turns the short way from a pose it often
# takes, so the sleeve never spins round when a hand rises past the elbow.
func segment(id:int,a:Vector3,b:Vector3,rest:Basis)->void:
	var v:=a-b
	var reach:=maxf(v.length(),.001)
	var align:=Basis(Quaternion(rest.y,v/reach))*rest
	align.y*=reach/float(LENGTH[id])
	limbs[id].transform=Transform3D(align,(a+b)*.5)

# Two-link bend in the plane of the pole, with a soft limit at full reach.
static func joint(a:Vector3,b:Vector3,pole:Vector3,reach:float)->Vector3:
	var axis:=(b-a).normalized()
	var bend:=(pole-axis*pole.dot(axis)).normalized()
	var depth:=sqrt(maxf(.0016,reach*reach-.25*a.distance_squared_to(b)))
	return (a+b)*.5+bend*depth

# Certainly outside the picture, with room to spare for arms, rifle and a turn.
func unseen()->bool:
	if !is_inside_tree():return false
	if !visible:return true
	var eye:=get_viewport().get_camera_3d()
	if !eye:return false
	var p:Vector3=eye.global_transform.affine_inverse()*(global_position+Vector3.UP)
	var ahead:=maxf(0.,-p.z)
	return p.z>4. or absf(p.x)>ahead*tan(deg_to_rad(minf(eye.fov,150.)*.5))*2.4+4.

# The free hand has just let go of a stone.
func toss()->void:
	if thrown>.9:thrown=0.

const UPPER_REST=Basis(Vector3(1,0,0),Vector3(0,.70711,.70711),Vector3(0,-.70711,.70711))
const SHIN_REST=Basis(Vector3(1,0,0),Vector3(0,.70711,-.70711),Vector3(0,.70711,.70711))
const FORE_REST=Basis(Vector3(1,0,0),Vector3(0,0,1),Vector3(0,-1,0))

func pose(dt:float,posture:float,moving:float,pitch:float,air:bool,slide:bool,ads:bool,load:float,travel:Vector3=Vector3.FORWARD)->void:
	if !is_finite(posture+pitch+load+travel.x+travel.y+travel.z) or !position.is_finite():return
	dt=clampf(dt,0.,1.) if is_finite(dt) else 0.
	# A body nobody can see (only its shadow, perhaps) moves at a third of the
	# rate. All springs are exact, so it is right again the moment it is seen.
	if dt>0. and begun and unseen():
		saved+=dt
		saved_plunge=maxf(saved_plunge,-travel.y if air else 0.)
		if saved<.03:return
		dt=saved
	else:dt=minf(dt+saved,1.)
	saved=0.
	if air:plunge=maxf(plunge,saved_plunge)
	saved_plunge=0.
	var place:=position
	var yaw:=rotation.y
	var cut:=!begun or dt<=0. or dt>.12 or place.distance_squared_to(gait.last_at)>2.25
	begun=true
	# --- what the hunter is doing
	var glass:=false
	var brace:=0.
	var heart:=0.
	var running:=moving>4.2
	if is_instance_valid(wearer):
		glass=wearer.glass;brace=wearer.brace;heart=wearer.heart;running=wearer.running
		if wearer.throw_wait>last_wait+.5:toss()
		last_wait=wearer.throw_wait
	# A fall is felt as fast as it was, once, on the machine of every player.
	var impact:=0.
	if air:plunge=maxf(plunge,-travel.y)
	if is_instance_valid(wearer) and wearer.get("landed")!=null:
		if last_landed>=0 and wearer.landed!=last_landed:impact=maxf(plunge,wearer.landing)
		last_landed=wearer.landed
	elif was_air and !air:impact=plunge
	was_air=air
	if impact>0. or !air:plunge=0.
	if impact<1.5:impact=0.
	if cut:stage=posture;stage_rate=0.
	else:
		var gap:=stage-posture
		var push:=(stage_rate+gap*34.)*dt
		var e:=exp(-34.*dt)
		stage=posture+(gap+push)*e;stage_rate=(stage_rate-push*34.)*e
	low=smoothstep(0.,1.,stage)
	crawl=clampf(stage-1.,0.,1.)
	if crawl<.004:crawl=0.
	var parent:=get_parent()
	var frame:Transform3D=(parent as Node3D).global_transform if parent is Node3D else Transform3D.IDENTITY
	gait.world=get_world_3d() if is_inside_tree() else null
	gait.advance(dt,place,yaw,travel if moving>.02 else Vector3(0.,travel.y,0.),low,crawl,air,slide,frame,impact)
	var flat:=smoothstep(0.,1.,crawl)
	var go:=gait.gain
	var twist:=gait.twist
	var beat:=gait.beat
	var sway:=gait.sway
	# --- weights
	gun_view.animate(dt,load)
	var busy:=load>0. or gun_view.report_age<1.3 or gun_view.work>.01
	var hold:=float(ads and !glass)
	var speeding:=float(running and !ads and !slide and !busy)*smoothstep(2.6,4.4,gait.speed)
	var idle_ease:=0. if ads or busy or air else smoothstep(.4,2.2,gait.speed)
	if cut:
		shouldered=hold;sprint=speeding;ease_down=idle_ease;alert=float(ads or busy);peer=float(glass);rested=brace;strain=heart
		heft=Vector3.ZERO;heft_rate=Vector3.ZERO
	else:
		shouldered=lerpf(shouldered,hold,1.-exp(-dt*17.))
		alert=lerpf(alert,float(ads or busy),1.-exp(-dt*12.))
		var k:=1.-exp(-dt*8.5)
		sprint=lerpf(sprint,speeding,k)
		ease_down=lerpf(ease_down,idle_ease,k)
		peer=move_toward(peer,float(glass),dt/.34)
		rested=lerpf(rested,brace,k)
		strain=lerpf(strain,heart,1.-exp(-dt*3.))
	gun_view.planted=rested
	thrown+=dt
	lungs=fposmod(lungs+dt*TAU*(.23+.34*strain),TAU)
	var raised:=smoothstep(0.,1.,shouldered)
	var gallop:=smoothstep(0.,1.,sprint)*(1.-flat)
	var relaxed:=ease_down*(1.-gallop)*(1.-flat)*(1.-.62*low)*(1.-alert)*(1.-.8*gait.skid)
	var looking:=smoothstep(0.,1.,peer)
	var breath:=sin(lungs)*(.35+1.35*strain)*(1.-.55*rested)
	var shock:float=1.8*(exp(-13.*gun_view.report_age)-exp(-70.*gun_view.report_age))*SHOVE[gun_view.model] if gun_view.report_age<1. else 0.
	# Throwing arm: a short whip over the shoulder, then down across the body.
	var fling:=smoothstep(0.,.13,thrown)*(1.-smoothstep(.44,.90,thrown)) if thrown<.9 else 0.
	var whip:=smoothstep(.06,.36,thrown) if fling>0. else 0.
	# --- back
	# On the way down the free hand plants while the hips are still up.
	var plant:=smoothstep(.02,.36,crawl)*(1.-smoothstep(.70,.96,crawl))
	var stoop:=-.135-.24*low*(1.-.35*gait.kneel)-.04*relaxed-.07*gallop
	stoop+=gait.lean.z+gait.dip*1.15-.05*looking*(1.-flat)
	stoop=lerpf(stoop,-1.50+.24*raised+.16*looking,smoothstep(0.,.62,crawl))
	stoop=lerpf(stoop,.27,gait.skid)
	stoop+=.055*shock*(1.-.6*flat)+.010*breath+clampf(pitch,-1.,1.)*.10*(1.-flat)-.05*raised*rested*(1.-flat)-.16*fling*(whip-.4)
	var open:=lerpf(lerpf(-.10,-.24,maxf(raised,.6*alert)),-.02,maxf(looking,gallop))*(1.-flat)
	open+=(.13*gait.hip_turn-twist*lerpf(.75,1.25,gallop))*(1.-.75*raised)*(1.-flat)-.075*shock+.42*fling*(whip-.35)
	var chest:=Basis.from_euler(Vector3(stoop,open,-gait.lean.x*.75+beat*.035-.03*fling))
	# Flat on the ground the chest rolls off the firing shoulder, and rocks
	# from one elbow to the other in a crawl.
	var rock:=0.
	if flat>0.:
		rock=sin(gait.phase+gait.slip)*go*flat*(1.-.7*raised)
		chest=chest*Basis(Vector3.UP,.20*raised*flat+.24*rock)
	var pelvis:=gait.pelvis
	if flat>0.:pelvis=pelvis*Basis(Vector3.UP,-.20*rock+.07*raised*flat)
	var hip:=gait.hip
	var waist:=hip+pelvis.y*.20
	var shoulder:=waist+chest.y*.37
	limbs[10].transform=Transform3D(pelvis,hip+pelvis.y*.1125)
	var swell:=1.+.012*breath
	limbs[0].transform=Transform3D(Basis(chest.x*swell,chest.y,chest.z*(1.+.022*breath)),waist+chest.y*.225)
	# --- rifle: weight makes it trail the turn, the landing and the stride
	if !cut:
		var pull:=Vector3(gait.dip*1.7+gait.acc.length()*-.0012,clampf(-gait.turning*.040,-.30,.30),gait.lean.x*.55)
		var w:=12.5
		var damp:=.52*w
		var wd:=w*.854
		var e2:=exp(-damp*dt)
		var c:=cos(wd*dt)*e2
		var s:=sin(wd*dt)*e2/wd
		var d:=heft-pull
		var v:=heft_rate
		heft=pull+d*c+(v+d*damp)*s
		heft_rate=v*c-(d*(w*w)+v*damp)*s
	var free:=1.-.88*raised
	var slack:=maxf(relaxed,maxf(gallop,looking))
	var elevation:=clampf(pitch,-1.18,1.18)*(1.-.55*slack)+(.03*flat-.102*(1.-flat))*(1.-raised)*(1.-slack)-.30*Gun.lowered(load)-.05*plant
	elevation+=-.52*relaxed+.24*gallop-.84*looking*(1.-flat)-.25*looking*flat+heft.x*free+.05*shock
	elevation+=(.020*cos(2.*(gait.phase+gait.slip)-1.1)*go*(1.-flat)*lerpf(.7,2.2,gallop)+.007*breath)*free*(1.-rested)
	var swing:=.22*plant+.40*relaxed+.98*gallop+.80*looking*(1.-flat)+heft.y*free
	swing+=(sway*.030*(1.-gallop)+sway*.13*gallop)*free+open*.35*slack
	var cant:=.10*relaxed-.30*gallop+heft.z*free+.24*fling+.07*rock
	var motion:Vector3=gun_view.handling_rotation(load)
	var barrel:=Basis.from_euler(Vector3(elevation,swing,cant))*Basis.from_euler(motion*Vector3(.24,.19,.52))
	var seat:=shoulder+Vector3(.136,-.061+.083*raised+.034*flat,.042-.063*flat)
	seat+=Vector3(-.03,-.055,-.03)*relaxed+Vector3(-.12,-.215,-.10)*gallop+Vector3(-.05,-.17,-.09)*looking*(1.-flat)+Vector3(-.02,-.06,-.02)*looking*flat
	seat+=Vector3(sway*lerpf(.008,.045,gallop),.007*breath+.009*cos(2.*(gait.phase+gait.slip)-.8)*go*(1.-flat),0.)*free
	seat+=barrel.z*.050*shock+gun_view.handling_offset(load)*Vector3(.23,.13,.55)
	# In a crawl each arm reaches out in turn and pulls the ground back.
	var hands_u:=gait.phase/TAU
	var haul:=go*flat*(1.-raised)*(1.-looking)
	if haul>.001:
		var u:=fposmod(hands_u-.25,1.)
		seat+=gait.way.rotated(Vector3.UP,-yaw)*.10*(1.-u*4. if u<.5 else -1.+2.*smoothstep(.5,1.,u))*haul+Vector3(0.,.03*maxf(0.,-sin(u*TAU)),0.)*haul
	var mount:=seat-barrel*Vector3(0.,-.158,.348)
	# --- head: level and on the target, whatever the body does below it
	var head:=shoulder+chest.y*.13+Vector3(.018-.4*gait.lean.x*.1,.040+.030*flat,-.054)
	var eye:=mount+barrel*Vector3(-.043,-.006,.243)
	var target:=shoulder+(eye-shoulder).limit_length(.244)
	target.y=maxf(target.y,shoulder.y+.112-.054*flat)
	head=head.lerp(target,raised*(1.-.72*Gun.lowered(load)))
	head+=barrel.z*.014*shock
	var nod:=pitch*.62+.05*shock-.10*gallop+.16*looking+gait.dip*.35
	var face:=Basis.from_euler(Vector3(nod,-.055*(1.-raised)+.25*heft.y*free-.10*fling,-.07*(1.-gallop)*(1.-looking)-.12*raised-gait.lean.x*.25))
	limbs[1].transform=Transform3D(face,head)
	gun_view.transform=Transform3D(barrel,mount)
	# --- hands that leave the rifle
	var inverse:=barrel.transposed()
	var hand_l:Vector3=mount+barrel*gun_view.wrist(0)
	var hand_r:Vector3=mount+barrel*gun_view.wrist(1)
	var show_glass:=looking>.02
	if show_glass:
		if !glasses:
			glasses=F.instance(self,Tailor.field_glasses());glasses.name="Glasses"
		# From the chest up to the eyes.
		var up:=smoothstep(.25,1.,looking)
		var sight:=Basis.from_euler(Vector3(lerpf(-.9,clampf(pitch,-1.2,1.2),up),0.,0.))
		var spot:=(shoulder+chest*Vector3(0.,-.16,-.24)).lerp(head+sight*Vector3(0.,-.012,-.235),up)
		glasses.transform=Transform3D(sight,spot)
		var grab:=smoothstep(.0,.85,looking)
		hand_l=hand_l.lerp(spot+sight*Vector3(-.082,-.070,.052),grab)
		hand_r=hand_r.lerp(spot+sight*Vector3(.082,-.070,.052),grab)
		gun_view.reach(0,inverse*(hand_l-mount),inverse*sight*Gun.aligned(Vector3(.36,.66,-.66),Vector3(-.86,.10,-.42)),grab)
		gun_view.reach(1,inverse*(hand_r-mount),inverse*sight*Gun.aligned(Vector3(-.36,.66,-.66),Vector3(.86,.10,-.42)),grab)
	if glasses:glasses.visible=show_glass
	if fling>.001:
		var path:=shoulder+Vector3(.30,.27,-.20).lerp(Vector3(.0,-.13,-.52),whip)
		hand_r=hand_r.lerp(path,fling)
		gun_view.reach(1,inverse*(hand_r-mount),inverse*Basis(Vector3.RIGHT,lerpf(.9,-1.1,whip)),fling)
	var prop:=maxf(plant,haul)
	if prop>.001:
		# The left hand takes weight: once on the way down, in turn in a crawl.
		var u:=fposmod(hands_u+.25,1.)
		var palm:=Vector3(-.27,.055,-.60)
		if haul>0.:
			var pull:=1.-u*4. if u<.5 else -1.+2.*smoothstep(.5,1.,u)
			var stretch_out:=Vector3(shoulder.x-.20,.060+.06*maxf(0.,-sin(u*TAU)),shoulder.z-.30)+gait.way.rotated(Vector3.UP,-yaw)*.20*pull
			palm=palm.lerp(stretch_out,haul/(haul+plant))
		var w2:=prop
		hand_l=hand_l.lerp(palm,w2)
		gun_view.reach(0,inverse*(hand_l-mount),inverse*Basis.from_euler(Vector3(.10,-.12,0.)),w2)
	# --- arms
	var arm_l:=shoulder+chest*Vector3(-.205,-.045,-.012)
	var arm_r:=shoulder+chest*Vector3(.205,-.045,-.012)
	arm_r+=barrel.z*.022*shock
	arm_l=reach_out(arm_l,hand_l);arm_r=reach_out(arm_r,hand_r)
	var wing:=.56+.78*flat+.25*gallop
	var bend_l:=joint(arm_l,hand_l,Vector3(-wing-.35*looking,-1.+.74*flat,.36),.338)
	var bend_r:=joint(arm_r,hand_r,Vector3(wing+.35*looking+.6*fling,-1.+.74*flat+.7*fling*(1.-whip),.36),.338)
	segment(2,arm_l,bend_l,UPPER_REST);segment(3,bend_l,hand_l,FORE_REST)
	segment(4,arm_r,bend_r,UPPER_REST);segment(5,bend_r,hand_r,FORE_REST)
	# --- legs
	var thigh:=Basis(Vector3.UP,gait.hip_turn+twist)
	var upper:=thigh*UPPER_REST
	var lower:=thigh*SHIN_REST
	for i in 2:
		var foot:=gait.left if i==0 else gait.right
		var s:=foot.side
		var a:=hip+pelvis*Vector3(.100*s,0.,0.)
		var pole:=thigh*Vector3(.13*s,0.,-1.)
		if gait.kneel>.001 and s>0.:pole+=Vector3(0.,-1.6,0.)*gait.kneel*clampf((foot.ankle.z-a.z-.10)*4.,0.,1.)
		if gait.skid>.001:pole=pole.lerp(Vector3(.10 if s<0. else 1.1,1.,-.5),gait.skid)
		if flat>0.:pole=pole.lerp(Vector3(1.*s,-.25,-.5),flat)
		var knee:=joint(a,foot.ankle,pole,Gait.LEG)
		# Knees rest on the ground, never in it.
		var bottom:=.075+gait.lift_y*(1.-flat)
		if knee.y<bottom+.05:knee.y=bottom+.05*exp((knee.y-bottom-.05)/.05)
		segment(6+i*2,a,knee,upper);segment(7+i*2,knee,foot.ankle,lower)
		footwear[i].transform=Transform3D(foot.turn,foot.ankle)
	loosen(dt,cut,Transform3D(Basis(Vector3.UP,yaw),place))

# A shoulder gives a little before an arm has to be longer than it is.
static func reach_out(a:Vector3,hand:Vector3)->Vector3:
	var v:=hand-a
	var far:=v.length()-.655
	return a+v*(minf(far,.09)/(far+.655)) if far>0. else a

# Strands and leaves trail each part, overshoot when it stops and settle. One
# spring for each part moves all of its strands, so it costs almost nothing.
func loosen(dt:float,cut:bool,at:Transform3D)->void:
	if cut:
		for i in PARTS.size():
			track[i]=at*limbs[i].position
			pace[i]=gait.vel;trail[i]=-gait.vel*.007;trail_rate[i]=Vector3.ZERO
	else:
		var w:=14.
		var damp:=.34*w
		var wd:=w*.9404
		var e:=exp(-damp*dt)
		var c:=cos(wd*dt)*e
		var s:=sin(wd*dt)*e/wd
		var keep:=exp(-dt*40.)
		var ww:=w*w
		for i in PARTS.size():
			var now:=at*limbs[i].position
			var v:=(now-track[i])/dt
			track[i]=now
			v=v+(pace[i]-v)*keep
			pace[i]=v
			var goal:=(v*-.0085).limit_length(.055)
			var d:=trail[i]-goal
			var r:=trail_rate[i]
			trail[i]=(goal+d*c+(r+d*damp)*s).limit_length(.075)
			trail_rate[i]=r*c-(d*ww+r*damp)*s
	for i in PARTS.size():
		if cut or shown[i].distance_squared_to(trail[i])>.0000016:
			shown[i]=trail[i]
			limbs[i].set_instance_shader_parameter("drag",trail[i])

# The body goes limp where it stands and drops under its own weight. Every part
# keeps the speed it had in the stride. strike() adds the push of the hit.
func fall(into:Node3D,running:Vector3,life:float)->Skeleton3D:
	var sk:=Skeleton3D.new()
	into.add_child(sk);sk.global_transform=global_transform
	var sim:=PhysicalBoneSimulator3D.new()
	var rests:Array[Transform3D]=[];rests.resize(PARTS.size())
	var number:=PackedInt32Array();number.resize(PARTS.size())
	for i:int in ORDER:
		var b:int=sk.get_bone_count()
		number[i]=b
		sk.add_bone(PARTS[i])
		var local:Transform3D=limbs[i].transform.translated_local(Vector3.UP*LENGTH[i]*.5).orthonormalized()
		rests[i]=local
		if PARENT[i]>=0:
			sk.set_bone_parent(b,number[PARENT[i]])
			local=rests[PARENT[i]].affine_inverse()*local
		sk.set_bone_rest(b,local)
	sk.reset_bone_poses()
	sk.add_child(sim)
	var bodies:Array=[];bodies.resize(PARTS.size())
	for i:int in ORDER:
		var attach:=BoneAttachment3D.new()
		sk.add_child(attach)
		attach.bone_name=PARTS[i]
		var reach:float=limbs[i].basis.y.length()
		var piece_mesh:=F.instance(attach,limbs[i].mesh,Vector3.DOWN*LENGTH[i]*.5*reach)
		piece_mesh.scale.y=reach
		if i in [3,5]:
			F.instance(attach,Tailor.relaxed_hand(style,1 if i==3 else -1),Vector3.DOWN*LENGTH[i]*reach)
		if i in [7,9]:
			var boot:=F.instance(attach,footwear[0].mesh)
			boot.transform=rests[i].affine_inverse()*footwear[0 if i==7 else 1].transform
		var bone:=PhysicalBone3D.new()
		bone.name="Joint"+str(i)
		bone.bone_name=PARTS[i]
		bone.mass=WEIGHT[i]
		bone.collision_layer=8;bone.collision_mask=1
		bone.linear_damp=DAMP;bone.angular_damp=TURN_DAMP
		bone.bounce=0.;bone.friction=1.
		bone.body_offset=Transform3D(Basis.IDENTITY,Vector3.DOWN*LENGTH[i]*.5)
		if i in [7,9]:
			# Knees only bend backward, from as straight as they are now.
			bone.joint_type=PhysicalBone3D.JOINT_TYPE_HINGE
			bone.joint_rotation=Vector3(0.,PI*.5,0.)
			var thigh:Vector3=limbs[i-1].basis.y.normalized()
			var shin:Vector3=limbs[i].basis.y.normalized()
			var bent:=rad_to_deg(thigh.angle_to(shin))
			bone.set("joint_constraints/angular_limit_enabled",true)
			bone.set("joint_constraints/angular_limit_lower",-minf(bent,60.))
			bone.set("joint_constraints/angular_limit_upper",maxf(8.,128.-bent))
		elif i>0:
			bone.joint_type=PhysicalBone3D.JOINT_TYPE_CONE
			bone.set("joint_constraints/swing_span",GIVE[i].x)
			bone.set("joint_constraints/twist_span",GIVE[i].y)
		var col:=CollisionShape3D.new()
		var shape:=CapsuleShape3D.new()
		shape.radius=minf(WIDTH[i]*.39,LENGTH[i]*.44)
		shape.height=maxf(LENGTH[i],shape.radius*2.)
		col.shape=shape
		bone.add_child(col)
		sim.add_child(bone)
		# A thin limb in a hard landing must not pass through the ground.
		PhysicsServer3D.body_set_enable_continuous_collision_detection(bone.get_rid(),true)
		bodies[i]=bone
	sim.active=true
	sim.physical_bones_start_simulation()
	var carried:=Vector3(running.x,clampf(running.y,-9.,2.),running.z).limit_length(8.)
	var ground:=Vector3(gait.vel.x,0.,gait.vel.z)
	for i in PARTS.size():
		# The swing of the stride itself, on top of the speed of the whole body.
		var own:=((pace[i]-ground)*Vector3(1.,.4,1.)).limit_length(2.6)*.55 if pace.size()>i and pace[i].is_finite() else Vector3.ZERO
		bodies[i].linear_velocity=carried+own
	# The legs give way first, so the body folds instead of toppling like a post.
	var ahead:=-global_basis.z
	for i in [7,9]:
		bodies[i].linear_velocity+=ahead*1.6
		bodies[i-1].linear_velocity+=ahead*.8
	settle(sk,sim)
	var timer:=sk.get_tree().create_timer(life)
	timer.timeout.connect(sk.queue_free)
	return sk

# A push on the part that was hit, and the turn it gives the whole body: a hit
# in one shoulder spins the chest, a hit below the belt takes the legs away.
# Never enough to throw the body.
static func strike(sk:Skeleton3D,at:Vector3,direction:Vector3,gun:int)->void:
	if !is_instance_valid(sk) or direction.length()<.01:return
	for sim in sk.get_children():
		if !(sim is PhysicalBoneSimulator3D):continue
		var nearest:PhysicalBone3D=null
		var best:=INF
		var middle:=Vector3.ZERO
		var mass:=0.
		for b in sim.get_children():
			if !(b is PhysicalBone3D):continue
			middle+=b.global_position*b.mass;mass+=b.mass
			var d:float=b.global_position.distance_squared_to(at)
			if d<best:best=d;nearest=b
		if !nearest:return
		middle/=mass
		var way:=direction.normalized()
		way.y=minf(way.y,0.)
		var shove:float=PUNCH[clampi(gun,0,2)]
		var push:Vector3=way*minf(shove/nearest.mass,1.7)
		# Angular momentum about the middle, over the inertia of a standing man.
		# Round the long axis a body turns far more easily than end over end.
		var arm:=(at-middle).limit_length(.9)
		var torque:=arm.cross(way*shove)
		var spin:=Vector3(torque.x/11.,torque.y/2.2,torque.z/11.).limit_length(2.2)
		for b in sim.get_children():
			if !(b is PhysicalBone3D):continue
			var turn:=spin.cross(b.global_position-middle)
			turn.y=minf(turn.y,.25)
			b.linear_velocity+=turn
			b.angular_velocity+=spin*.8
		nearest.linear_velocity+=push
		nearest.angular_velocity+=(at-nearest.global_position).cross(push).limit_length(.6)*2.4

# Once down, the body comes to rest instead of rolling on down a slope.
static func settle(sk:Skeleton3D,sim:PhysicalBoneSimulator3D)->void:
	var rest:=Timer.new()
	rest.wait_time=.3;rest.autostart=true
	rest.process_callback=Timer.TIMER_PROCESS_PHYSICS
	sk.add_child(rest)
	var age:=[0.]
	rest.timeout.connect(func():
		age[0]+=rest.wait_time
		var root:PhysicalBone3D=sim.get_child(0)
		if age[0]<1.4 or root.gravity_scale<.99 or root.linear_velocity.length()>2.2:return
		# Step by step, so nothing stops dead and nothing creeps on downhill.
		var hold:float=minf(root.linear_damp*3.+2.,55.)
		if hold>=55.:rest.stop()
		for b in sim.get_children():
			if b is PhysicalBone3D:b.linear_damp=hold;b.angular_damp=maxf(b.angular_damp,hold))
