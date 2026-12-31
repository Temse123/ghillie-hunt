class_name ScoutBody
extends Node3D
const F=preload("res://scripts/world/forge.gd")
const Tailor=preload("res://scripts/movement/tailor.gd")
const Gun=preload("res://scripts/combat/rifle.gd")
const PARTS=["body","hood","arm_l","fore_l","arm_r","fore_r","leg_l","shin_l","leg_r","shin_r"]
const PARENT=[-1,0,0,2,0,4,0,6,0,8]
const LENGTH=[.65,.33,.32,.34,.32,.34,.44,.435,.44,.435]
# Kilograms of each part with clothing and gear, about 80 in all.
const WEIGHT=[33.,7.,3.6,2.6,3.6,2.6,8.4,5.4,8.4,5.4]
# How far each joint gives, in degrees: swing, then twist.
const GIVE=[Vector2.ZERO,Vector2(38,30),Vector2(62,35),Vector2(48,25),Vector2(62,35),Vector2(48,25),Vector2(52,18),Vector2.ZERO,Vector2(52,18),Vector2.ZERO]
const DAMP=.12
const TURN_DAMP=2.4
# Push of a hit in newton seconds: Alder, Merlin, Cairn.
const PUNCH=[15.,20.,29.]
const WIDTH=[.52,.38,.155,.145,.155,.145,.216,.169,.216,.169]
static var shared:Dictionary={}
var limbs:Array=[]
var footwear:Array=[]
var gun_view=Gun.new()
var style:int=-1
var phase:float=0
var low:float=0
var stage:float=0
var crawl:float=0
var tumble:float=0
var shouldered:=0.
var armature:Skeleton3D
var animation:=AnimationPlayer.new()
var mixer:=AnimationTree.new()

func setup(skin:int,rifle:int,wrap:int)->void:
	if !limbs.size():
		for j in PARTS.size():limbs.append(F.instance(self,piece(j,skin)))
		for j in 2:footwear.append(F.instance(self,Tailor.boot(skin)))
		add_child(gun_view)
		add_child(animation)
		var library:=AnimationLibrary.new()
		var anim:=Animation.new()
		anim.length=3.2;anim.loop_mode=Animation.LOOP_LINEAR
		var track:=anim.add_track(Animation.TYPE_VALUE)
		anim.track_set_path(track,NodePath(".:tumble"))
		anim.track_insert_key(track,0,0.0);anim.track_insert_key(track,1.6,.011);anim.track_insert_key(track,3.2,0.0)
		library.add_animation("breathe",anim)
		animation.add_animation_library("",library)
		add_child(mixer);mixer.anim_player=mixer.get_path_to(animation)
		var blend:=AnimationNodeBlendTree.new()
		var node:=AnimationNodeAnimation.new();node.animation="breathe"
		blend.add_node("Idle",node);blend.connect_node("output",0,"Idle")
		mixer.tree_root=blend;mixer.active=true
	elif style!=skin:
		for j in PARTS.size():limbs[j].mesh=piece(j,skin)
		for boot in footwear:boot.mesh=Tailor.boot(skin)
	style=skin
	gun_view.setup(rifle,wrap,-1,skin)

static func piece(j:int,skin:int)->Mesh:
	var id:=skin*100+j
	if !shared.has(id):shared[id]=Tailor.piece(j,skin)
	return shared[id]

func segment(id:int,a:Vector3,b:Vector3)->void:
	var v:=a-b
	var align:=Basis(Quaternion(Vector3.UP,v.normalized()))
	var stretch:=Vector3(1.,v.length()/LENGTH[id],1.)
	limbs[id].transform=Transform3D(align.scaled_local(stretch),(a+b)*.5)

# Two-link bend in the plane of the pole, with a soft limit at full reach.
static func joint(a:Vector3,b:Vector3,pole:Vector3,reach:float)->Vector3:
	var axis:=(b-a).normalized()
	var bend:=(pole-axis*pole.dot(axis)).normalized()
	var depth:=sqrt(maxf(.0016,reach*reach-.25*a.distance_squared_to(b)))
	return (a+b)*.5+bend*depth

func pose(dt:float,posture:float,moving:float,pitch:float,air:bool,slide:bool,ads:bool,load:float,travel:Vector3=Vector3.FORWARD)->void:
	stage=lerpf(stage,posture,1.-exp(-dt*22.))
	if absf(stage-posture)<.004:stage=posture
	low=smoothstep(0.,1.,clampf(stage,0.,1.)-clampf(stage-1.,0.,1.))
	crawl=smoothstep(0.,1.,clampf(stage-1.,0.,1.))
	# Mid-way to the ground the free hand plants, hips lead and one knee drops.
	var plant:=sin(crawl*PI)
	var kneel:=sin(clampf(stage,0.,1.)*PI)
	phase+=dt*clampf(moving*2.6,3.0,16.0)
	var step_size:=clampf(moving/4.6,0,1)
	var heading:=Vector3(travel.x,0.,travel.z).normalized()
	# Shorter lateral steps keep the feet on their respective sides.
	var stride:=-heading*Vector3(.115,0.,.413)
	var weight:=sin(phase)*step_size
	var root:=Vector3(.022*weight,.923-.374*low-.703*crawl+.075*plant+tumble-.028*absf(weight),.10*plant)
	var lean:float=-.135-.30*low-1.14*crawl-.16*plant-.10*kneel+pitch*.1
	if slide:lean=.36
	var spine:=Basis(Vector3.RIGHT,lean)*Vector3.UP
	var shoulder:=root+spine*.57
	segment(0,root+spine*.65,root)
	shouldered=lerpf(shouldered,float(ads),1.-exp(-dt*23.))
	var raised:=shouldered
	var elevation:=clampf(pitch,-1.18,1.18)-.102*(1.-raised)-.30*Gun.lowered(load)-.34*plant
	# Pivot at the shoulder before solving both arms to the animated wrists.
	gun_view.animate(dt,load)
	var motion:Vector3=gun_view.handling_rotation(load)
	var barrel:=Basis(Vector3.RIGHT,elevation)*Basis.from_euler(motion*Vector3(.24,.19,.52))
	var seat:=shoulder+Vector3(.136,-.061+.083*raised+.034*crawl,.042-.063*crawl)
	seat+=gun_view.handling_offset(load)*Vector3(.23,.13,.55)
	var mount:=seat-barrel*Vector3(0,-.158,.348)
	var head:=shoulder+Vector3(.018,.168-.091*crawl,-.072-.096*crawl)
	# Align the eye with the ocular at normal elevations. Limit how far
	# the neck follows it at the extremes or while cycling a magazine.
	var eye:=mount+barrel*Vector3(-.043,-.006,.243)
	var target:=shoulder+(eye-shoulder).limit_length(.244)
	target.y=maxf(target.y,shoulder.y+.112-.054*crawl)
	head=head.lerp(target,raised*(1.-.72*Gun.lowered(load)))
	limbs[1].position=head
	limbs[1].rotation=Vector3(pitch*.62,-.055*(1.-raised),-.07-.12*raised)
	gun_view.transform=Transform3D(barrel,mount)
	var drag:Vector3=global_basis*(-heading)*.021*step_size
	for part in limbs:part.set_instance_shader_parameter("drag",drag)
	for i in 2:
		var sign_x:=i*2-1
		var a:=shoulder+Vector3(sign_x*.211,-.047,-.091 if i==0 else .035)
		var hand:Vector3=mount+barrel*gun_view.wrist(i)
		if i==0 and plant>.001:
			# The rifle rides in the strong hand while the other takes the weight.
			var palm:=Vector3(shoulder.x-.25,.055,shoulder.z-.20)
			hand=hand.lerp(palm,smoothstep(.12,.7,plant))
			gun_view.reach(0,barrel.inverse()*(hand-mount),barrel.inverse()*Basis(Vector3.RIGHT,.10),smoothstep(.12,.7,plant))
		var arm:=joint(a,hand,Vector3(sign_x*(.56+.78*crawl),-1.+.74*crawl,.36),.338)
		segment(2+i*2,a,arm);segment(3+i*2,arm,hand)
		var hip:=root+Vector3(.107*sign_x,0,0)
		var swing:=weight*sign_x
		var step:=stride*swing
		var lift:=maxf(0,-cos(phase)*sign_x)*step_size
		var foot:=Vector3(.168*sign_x,.116+lift*.204,.079*sign_x*(1.-step_size)+low*.12-.15*kneel*sign_x)+step
		var knee:=joint(hip,foot,Vector3(.16*sign_x,-.02,-1.),.418)
		var ankle:=-.24*lift
		if slide:
			knee=hip+Vector3(0,-.116,-.381)
			foot=knee+Vector3(0,-.29,-.321)
			ankle=.59
		elif air:
			knee.z-=.19;knee.y+=.17
			foot=hip+Vector3(0,-.68,.18)
			ankle=-.43
		if crawl>.001:
			var prone_knee:=hip+Vector3(.138*sign_x,-.082,.371)+step*.19
			knee=knee.lerp(prone_knee,crawl)
			foot=foot.lerp(prone_knee+Vector3(-.103*sign_x,.066,.412),crawl)
			ankle=lerpf(ankle,-1.32,crawl)
		segment(6+i*2,hip,knee);segment(7+i*2,knee,foot)
		footwear[i].transform=Transform3D(Basis(Vector3.UP,-sign_x*.152)*Basis(Vector3.RIGHT,ankle),foot)

# The body goes limp where it stands and drops under its own weight. It keeps
# the speed it was running at. strike() adds the small push of the hit.
func fall(into:Node3D,running:Vector3,life:float)->Skeleton3D:
	var sk:=Skeleton3D.new()
	into.add_child(sk);sk.global_transform=global_transform
	var sim:=PhysicalBoneSimulator3D.new()
	var rests:Array[Transform3D]=[]
	for i in PARTS.size():
		var b:int=sk.get_bone_count()
		sk.add_bone(PARTS[i])
		var local:Transform3D=limbs[i].transform.translated_local(Vector3.UP*LENGTH[i]*.5).orthonormalized()
		rests.append(local)
		if PARENT[i]>=0:
			sk.set_bone_parent(b,PARENT[i])
			local=rests[PARENT[i]].affine_inverse()*local
		sk.set_bone_rest(b,local)
	sk.reset_bone_poses()
	sk.add_child(sim)
	var bodies:Array=[]
	for i in PARTS.size():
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
		shape.height=LENGTH[i]
		col.shape=shape
		bone.add_child(col)
		sim.add_child(bone)
		bodies.append(bone)
	sim.active=true
	sim.physical_bones_start_simulation()
	var carried:=Vector3(running.x,clampf(running.y,-9.,2.),running.z).limit_length(8.)
	for b in bodies:b.linear_velocity=carried
	# The legs give way first, so the body folds instead of toppling like a post.
	var ahead:=-global_basis.z
	for i in [7,9]:
		bodies[i].linear_velocity+=ahead*1.6
		bodies[i-1].linear_velocity+=ahead*.8
	settle(sk,sim)
	var timer:=sk.get_tree().create_timer(life)
	timer.timeout.connect(sk.queue_free)
	return sk

# A push on the part that was hit, never enough to throw the body.
static func strike(sk:Skeleton3D,at:Vector3,direction:Vector3,gun:int)->void:
	if !is_instance_valid(sk) or direction.length()<.01:return
	for sim in sk.get_children():
		if !(sim is PhysicalBoneSimulator3D):continue
		var nearest:PhysicalBone3D=null
		var best:=INF
		for b in sim.get_children():
			if !(b is PhysicalBone3D):continue
			var d:float=b.global_position.distance_squared_to(at)
			if d<best:best=d;nearest=b
		if !nearest:return
		var way:=direction.normalized()
		way.y=minf(way.y,0.)
		var push:Vector3=way*minf(PUNCH[clampi(gun,0,2)]/nearest.mass,1.7)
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
		rest.stop()
		for b in sim.get_children():
			if b is PhysicalBone3D:b.linear_damp=20.;b.angular_damp=40.)
