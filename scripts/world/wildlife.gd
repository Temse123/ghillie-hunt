extends Node3D
# One roe deer on screen. Fauna decides where it goes, this only draws it.
const BUCK=preload("res://assets/wildlife/roe_deer.glb")
const Herd=preload("res://scripts/world/fauna.gd")
const SHELLS=9
# Three winter coats, each with and without the short-range fur layers.
static var coats:Dictionary={}
static var soaked:=-1
var land
var motion:AnimationPlayer
var rig:Skeleton3D
var skin:MeshInstance3D
var eyes:Array=[]
var offsets:Dictionary={}
var hue:=0
var furry:=false
var age:=0.
var elapsed:=0.
var owed:=0.
var shown:=-1
var model:Node3D
var lying:=0.

func place(valley,b)->void:
	land=valley;age=b.id*1.82;hue=b.id%3
	model=BUCK.instantiate()
	add_child(model)
	scale=Vector3.ONE*(1.02 if !b.leader else [.93,.72][b.id%2])
	motion=model.find_children("*","AnimationPlayer")[0]
	rig=model.find_children("*","Skeleton3D")[0]
	motion.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for clip in motion.get_animation_list():motion.get_animation(clip).loop_mode=Animation.LOOP_LINEAR
	skin=model.find_children("*","MeshInstance3D")[0]
	if !coats.has(hue):tan_hide(hue,skin.get_active_material(0))
	skin.material_override=coats[hue]
	skin.gi_mode=GeometryInstance3D.GI_MODE_DYNAMIC
	skin.visibility_range_end=260.
	var head:=BoneAttachment3D.new()
	rig.add_child(head);head.bone_name="head"
	var iris:=StandardMaterial3D.new()
	iris.albedo_color=Color("21170f")
	iris.roughness=.094;iris.metallic=.19
	iris.clearcoat_enabled=true
	var bead:=SphereMesh.new()
	bead.radial_segments=16;bead.rings=8
	bead.radius=.0118;bead.height=.0236;bead.material=iris
	for side in [-1.,1.]:
		var eye:=MeshInstance3D.new()
		eye.mesh=bead;eye.gi_mode=GeometryInstance3D.GI_MODE_DYNAMIC;head.add_child(eye)
		eye.position=Vector3(side*.0525,.068,.021)
		eye.rotation.x=.46;eye.scale=Vector3(.77,1.20,.87)
		eye.visibility_range_end=30.
		eyes.append(eye)
	position=b.pos;rotation.y=b.yaw
	change(b.state,0.)
	motion.advance(age)

static func tan_hide(i:int,src)->void:
	var plain:=ShaderMaterial.new()
	plain.shader=preload("res://shaders/coat.gdshader")
	plain.set_shader_parameter("fur",src.albedo_texture)
	plain.set_shader_parameter("grain",src.normal_texture)
	plain.set_shader_parameter("sheen",src.roughness_texture)
	plain.set_shader_parameter("hue",[.95,.82,1.2][i])
	coats[i]=plain
	# Alpha-tested shells build a short coat, used only within a few metres.
	var stack:ShaderMaterial=plain.duplicate()
	coats[i+3]=stack
	for j in SHELLS:
		var layer:ShaderMaterial=plain.duplicate()
		layer.next_pass=null
		layer.set_shader_parameter("shell",(j+1.)/SHELLS)
		stack.next_pass=layer
		stack=layer

static func soak(wet:int)->void:
	if wet==soaked:return
	soaked=wet
	for first in coats.values():
		var coat=first
		while coat:
			coat.set_shader_parameter("wetness",float(wet))
			coat=coat.next_pass

func change(state:int,blend:float=.24)->void:
	shown=state;elapsed=0.
	motion.play(["idle","graze","walk","idle","trot","trot","idle","graze","walk","idle","idle"][state],blend)

func accent(bone:String,rotation_delta:Vector3)->void:
	var idx:=rig.find_bone(bone)
	if idx<0:return
	var q:=rig.get_bone_pose_rotation(idx)
	offsets[idx]=q
	rig.set_bone_pose_rotation(idx,q*Quaternion.from_euler(rotation_delta))

# Turn a leg bone about the line across the body, wherever its own axes point.
func fold(bone:String,by:float)->void:
	var idx:=rig.find_bone(bone)
	if idx<0:return
	var up:=rig.get_bone_global_pose(rig.get_bone_parent(idx)).basis
	if !offsets.has(idx):offsets[idx]=rig.get_bone_pose_rotation(idx)
	rig.set_bone_pose_rotation(idx,(up.inverse()*Basis(Vector3.RIGHT,by)*rig.get_bone_global_pose(idx).basis).get_rotation_quaternion())

# Down in the grass with the legs tucked under.
func recline(amount:float)->void:
	model.position.y=-.40*amount
	if amount<.01:return
	for s in ["_L","_R"]:
		for joint in [["forearm",-1.35],["front_cannon",2.75],["thigh",-.75],["shin",1.45],["hind_cannon",-1.75]]:fold(joint[0]+s,joint[1]*amount)

func tick(dt:float,b,eye:Vector3,wet:int,lens:=0.,ahead:=true)->void:
	soak(wet)
	var ease_in:=1.-exp(-dt*28.)
	position=b.pos if position.distance_squared_to(b.pos)>16. else position.lerp(b.pos,ease_in)
	rotation.y=lerp_angle(rotation.y,b.yaw,ease_in)
	if b.state!=shown:change(b.state,.12 if b.state==Herd.RUN else .24)
	var away:=eye.distance_to(position)
	var near:=away<(19. if furry else 16.)
	if near!=furry:
		furry=near
		skin.material_override=coats[hue+3] if near else coats[hue]
	age+=dt;elapsed+=dt;owed+=dt
	# Out of view or past its drawing range, the skeleton can wait.
	if !ahead or away>262.:return
	if owed<(0. if lens<45. else .05 if lens<110. else .13):return
	var step:=minf(owed,.5);owed=0.
	var dir:=Vector3(sin(b.yaw),0,cos(b.yaw))*.5
	var pitch:float=-atan2(land.floor_at(b.pos.x+dir.x,b.pos.z+dir.z)-land.floor_at(b.pos.x-dir.x,b.pos.z-dir.z),1.)
	rotation.x=lerp_angle(rotation.x,pitch,1.-exp(-step*6.))
	motion.speed_scale=clampf(b.pace/3.1,.7,2.2) if shown==Herd.RUN else clampf(b.pace/1.2,.35,1.3) if shown==Herd.WALK else 1.
	for key in offsets:rig.set_bone_pose_rotation(key,offsets[key])
	offsets.clear()
	motion.advance(step)
	lying=move_toward(lying,float(shown==Herd.REST),step*(.7 if shown<=Herd.WALK or shown==Herd.REST else 3.))
	recline(smoothstep(0.,1.,lying))
	if away>60.:return
	var tension:=smoothstep(0.,.2,elapsed) if shown==Herd.ALERT else 0.
	accent("ear_L",Vector3(.09*sin(age*2.),.43*pow(maxf(0.,sin(age*3.3)),20)+tension*.4,0.))
	accent("ear_R",Vector3(0.,-.37*pow(maxf(0.,sin(age*2.8+.5)),24)-tension*.37,.06*cos(age*2.1)))
	accent("head",Vector3(tension*.18,.035*sin(age*1.79),.044*sin(age*1.22)))
	accent("chest",Vector3(.013*sin(age*2.86),.012*cos(age),0.))
	var lid:=1.-.96*pow(maxf(0.,cos(age*1.37)),260)
	for bead in eyes:bead.scale.z=.87*lid
