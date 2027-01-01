class_name Foliage
extends RefCounted
const F=preload("res://scripts/world/forge.gd")
var rng:=RandomNumberGenerator.new()
# Extra detail draws from its own numbers and leaves every older shape as it was.
var twist:=RandomNumberGenerator.new()
var leaf:=ShaderMaterial.new()
var grass:=ShaderMaterial.new()
var meshes:Array=[]
# Lighter stand-ins that only draw into the shadow map, by plain mesh.
var casters:Dictionary={}
func shade(mesh:Mesh,stems,leaves)->void:
	var low:=ArrayMesh.new()
	stems.cast(low,bark,false)
	leaves.cast(low,leaf,true)
	casters[mesh]=low
const B=preload("res://scripts/world/botany.gd")
const M=preload("res://scripts/world/materials.gd")
var bark:=M.surface("pine_bark","2k")
var rock:=M.surface("mossy_rock","1k",true)
var wind:=1.
const Air=preload("res://scripts/combat/wind.gd")
const Suit=preload("res://scripts/world/ghillie.gd")
# Communities that take turns across the field, each with an atlas tile for every
# card of a clump: lush meadow, seeding grass, flowers and umbels, tired hay, and in
# the shade of trees wood-rush with moss, then sedge with fern. tools/sward.mjs
# lists the tiles.
const SWARD=[9,0,1,11,10, 3,9,8,0,1, 1,15,11,9,0, 12,3,8,9,14, 13,10,0,4,13, 10,13,4,0,10]
const PETALS=[Color("dfb92c"),Color("b5503a"),Color("6f7fb5"),Color("e6e1d0")]
# Height of the wild field. At this value a crouched hunter shows as much as before
# the cards grew fuller, at every distance and quality level.
const STATURE=.89
static var drifts:Texture2D
# Where the gusts have got to. Kept by adding up the wind, so a change of heading
# or strength bends their course and never makes them jump.
var gusts:=Vector2.ZERO
var air:=Vector2.ZERO
var flutter:=0.
var blown:=-1
# Holds the wind where it is. Only tests set it.
var becalmed:=false

# Hue, dryness, kind and height, each with its own grain. A fixed seed, so all
# players walk through the same field.
static func drift_map()->Texture2D:
	if drifts:return drifts
	var layers:=[]
	for i in 4:
		var n:=FastNoiseLite.new()
		n.seed=811+i*37
		n.noise_type=FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency=[.022,.040,.034,.075][i]
		n.fractal_octaves=[3,3,2,2][i]
		layers.append(n.get_seamless_image(256,256).get_data())
	var data:=PackedByteArray()
	data.resize(256*256*4)
	for i in 256*256:
		for k in 4:data[i*4+k]=layers[k][i]
	drifts=ImageTexture.create_from_image(Image.create_from_data(256,256,false,Image.FORMAT_RGBA8,data))
	return drifts

func _init(map:int)->void:
	rng.seed=272+map
	leaf.shader=preload("res://shaders/canopy.gdshader")
	leaf.set_shader_parameter("sheet",preload("res://assets/pbr/canopy.png"))
	leaf.set_shader_parameter("sheet_n",preload("res://assets/pbr/canopy_n.png"))
	grass.shader=preload("res://shaders/meadow.gdshader")
	grass.set_shader_parameter("sheet",preload("res://assets/pbr/meadow.png"))
	grass.set_shader_parameter("sheet_n",preload("res://assets/pbr/meadow_n.png"))
	grass.set_shader_parameter("drifts",drift_map())
	grass.set_shader_parameter("stature",STATURE)
	grass.set_shader_parameter("sward",PackedFloat32Array(SWARD))
	grass.set_shader_parameter("petals",PackedColorArray(PETALS))
	var c:Color=Color(.98,1.01,.90)
	twist.seed=9041+map
	meshes=[tree(false,false),tree(true,false),tree(false,true),shrub(),stone(),log_mesh(),tuft(c),fern(c),flowers(),litter(),bracken(c),vine(),distant()]
	meshes.append(golden())
func react(p:Vector3)->void:
	leaf.set_shader_parameter("walker",p)
	if becalmed or blown==Engine.get_process_frames():return
	breathe((Engine.get_main_loop() as SceneTree).root.get_process_delta_time())
	blown=Engine.get_process_frames()
# Plants and suits take the very wind that carries the bullets. It eases in by time
# and not by frame, so it looks alike at any frame rate.
func breathe(dt:float)->void:
	var now:=Vector2(Air.now.x,Air.now.z)
	air=air.lerp(now,1.-exp(-dt*2.2)) if blown>=0 else now
	gusts+=air*1.8*dt
	var force:=clampf(air.length()/8.,0.,1.)
	flutter=fmod(flutter+dt*(.55+1.5*force),TAU)
	# In still air the field barely stirs, as the loose ends of the suits do.
	var push:=(air.normalized() if air.length()>.05 else Vector2(.9,.4))*maxf(.05,pow(force,.7))
	var gale:=Vector4(push.x,push.y,gusts.x,gusts.y)
	for mat:ShaderMaterial in [leaf,grass,bark,rock,Suit.cloth(),Suit.cloth(true)]+Suit.yarns.values():
		mat.set_shader_parameter("gale",gale)
		mat.set_shader_parameter("flutter",flutter)
func climate(wet:bool)->void:
	for mat in [leaf,grass,bark,rock]:
		mat.set_shader_parameter("rain",1. if wet else 0.)
		mat.set_shader_parameter("motion",wind*(1.52 if wet else 1.))
# Atlas tiles are cropped to the drawn part, so cards waste less fill.
func leafy(needle:bool)->Rect2:
	var i:=rng.randi_range(0,3)
	if needle:return Rect2((i+.12)*.25,.5+.012,.19,.488)
	return Rect2((i+.17)*.25,.02,.165,.48)
func herb(i:int,inset:float=0.)->Rect2:
	return Rect2((i%4+inset)*.25+.001,(i/4)*.2+.0008,(1.-2.*inset)*.25-.002,.1988)
# A card whose tile the shader picks by where the clump stands.
func plot(slot:int)->Rect2:
	return Rect2(slot+.004,2.004,.992,.994)
func radial(a:float)->Vector3:return Vector3(cos(a),0,sin(a))

func tree(pine:bool,sapling:bool)->Mesh:
	var trunk=B.new()
	var crown=B.new()
	var up:=Vector3.UP
	var tone:=Color(.71,.66,.62) if pine else Color(.90,.89,.84) if sapling else Color(.80,.80,.75)
	var r:=.232 if pine else .308
	var lean:=radial(rng.randf()*TAU)
	var h:=12.35 if pine else 9.6
	var stem:=[]
	var radii:=[]
	for y in [-.53,-.05,.16,.38,.75,1.4,2.1,2.9,3.7,4.6,5.8,7.,8.,8.8,h]:
		var t:float=y/h
		stem.append(up*y+lean*(.18*t+.32*t*t)+radial(y*1.3)*.042+radial(y*3.1+1.)*.018*smoothstep(1.,3.,y))
		radii.append(r*(1.-pow(maxf(t,0),1.78 if pine else 1.2)*.955+maxf(0.,1.-absf(y)*1.45)*.42))
	trunk.limb(stem,radii,26,tone)
	# Buttress roots leave the flare, dip and disappear under the duff.
	for i in 9:
		var d:=radial(i*2.4+rng.randf()*.4)
		var side:=d.cross(up)
		var reach:=rng.randf_range(.75,1.62)
		var bend:=side*rng.randf_range(-.34,.34)
		trunk.limb([up*.52+d*r*.62,d*(r+.15)+up*.13,d*reach*.52+bend*.5+up*.035,d*reach*.80+bend+up*.004,d*reach+bend*1.7-up*.13],[.07,.125,.068,.042,.012],9,tone.darkened(.08),i%2==0)
	if pine:
		conifer(trunk,crown,tone,lean,h)
	else:
		broadleaf(trunk,crown,tone,lean,h,sapling)
	var mesh:=ArrayMesh.new()
	trunk.attach(mesh,bark,.036,.018)
	crown.attach(mesh,leaf,.05,.024)
	# Room for the crowns that grow wider or taller than the model.
	mesh.custom_aabb=mesh.get_aabb().grow(.8)
	shade(mesh,trunk,crown)
	return mesh

func conifer(trunk,crown,tone:Color,lean:Vector3,h:float)->void:
	var up:=Vector3.UP
	# Dead, bare snags below the living crown.
	for i in 9:
		var y:=rng.randf_range(1.5,3.9)
		var d:=radial(i*2.4+rng.randf())
		var root:=up*y+lean*(.18*y/h)
		var end:=root+d*rng.randf_range(.32,.95)+up*rng.randf_range(-.16,.05)
		trunk.limb([root,root.lerp(end,.55)+up*.03,end],[.021,.012,.003],5,tone.darkened(.2),false)
	var count:=74
	for i in count:
		var f:=float(i)/count
		var a:=i*2.399+rng.randf_range(-.3,.3)
		var d:=radial(a)
		var side:=d.cross(up)
		var y:=lerpf(3.72,h-.45,pow(f,.93))+rng.randf_range(-.12,.12)
		var root:=up*y+lean*(.18*y/h+.32*y*y/h/h)
		var length:=lerpf(2.25,.42,pow(f,1.12))*rng.randf_range(.72,1.2)
		var fall:=lerpf(-.42,.26,f)*length+rng.randf_range(-.16,.1)
		var elbow:=root+d*length*.52+side*rng.randf_range(-.16,.16)+up*(fall*.36+.06)
		var tip:=root+length*d+side*rng.randf_range(-.18,.18)+up*fall
		trunk.limb([root,elbow,tip],[.036*(1.15-f),.02*(1.15-f),.003],6,tone,i%3==0)
		var heart:=root+up*-.55
		var hue:=rng.randf_range(.30,.70)
		for j in 4:
			var turn:=[0.,-.62,.62,rng.randf_range(-.3,.3)][j] as float
			var ray:=d.rotated(up,turn)
			var from:=root.lerp(elbow,[.18,.42,.5,.9][j])
			var reach:=length*([1.02,.72,.68,.55][j] as float)
			var end:=from+ray*reach+up*(fall*([.95,.8,.8,.4][j] as float)-(.06 if j<3 else .16)*length)
			var roll:=rng.randf_range(-.42,.42) if j<3 else rng.randf_range(.7,1.4)
			var span:=(ray.cross(up).normalized()*cos(roll)+up*sin(roll))*reach*.38
			crown.card(from,end,span,leafy(true),heart,Color(hue+rng.randf_range(-.1,.1),.42+.50*float(j<3)*.5+.33*f,1.,.72),.34,.055)
	# The leader carries upright shoots.
	for j in 5:
		var top:=up*(h-.7)+lean*.48
		var ray:=radial(j*2.4)
		crown.card(top,top+up*(1.05-.12*j)+ray*(.16+.07*j),ray.cross(up)*.27,leafy(true),top-up,Color(.62,1.,1.,.7),.2,.03)

func broadleaf(trunk,crown,tone:Color,lean:Vector3,h:float,sapling:bool)->void:
	var up:=Vector3.UP
	# A few boughs have died and stand bare between the living ones.
	for i in 5:
		var y:=twist.randf_range(2.9,6.8)
		var d:=radial(i*2.4+twist.randf()*1.6)
		var root:=up*y+lean*(.18*y/h+.32*y*y/h/h)
		var end:=root+d*twist.randf_range(.9,1.9)+up*twist.randf_range(.1,.9)
		var mid:=root.lerp(end,.5)+d.cross(up)*twist.randf_range(-.16,.16)+up*twist.randf_range(-.05,.12)
		var grey:=tone.lerp(Color(.95,.95,.92),.4)
		trunk.limb([root-d*.1,mid,end],[.042,.024,.004],6,grey,i%2==0)
		for j in 3:
			var from:=mid.lerp(end,j*.32)
			trunk.limb([from,from+(d.rotated(up,twist.randf_range(-1.1,1.1))+up*twist.randf_range(-.2,.6))*twist.randf_range(.22,.5)],[.012,.002],4,grey,false)
	var count:=13 if !sapling else 15
	var heart:=up*5.6+lean*.3
	for i in count:
		var f:=float(i)/count
		var a:=i*2.399+rng.randf_range(-.3,.3)
		var d:=radial(a)
		var side:=d.cross(up)
		var y:=lerpf(2.54,8.6,f)
		var root:=up*y+lean*(.18*y/h+.32*y*y/h/h)
		var length:=rng.randf_range(1.45,2.4)*(1.-f*f*.5)
		var rise:=rng.randf_range(1.05,2.2)*(1.-f*.45)
		var p1:=root+d*length*.34+side*rng.randf_range(-.18,.18)+up*rise*.30
		var p2:=root+d*length*.68+side*rng.randf_range(-.34,.34)+up*rise*rng.randf_range(.48,.66)
		var tip:=root+d*length+side*rng.randf_range(-.3,.3)+up*rise
		var w:=.105-f*.055
		trunk.limb([root-d*.1,p1,p2,tip],[w,w*.72,w*.42,.014],9,tone)
		for j in 6:
			var from:=p1.lerp(p2,.2+.8*j/3.) if j<3 else p2.lerp(tip,(j-2)/3.)
			var ray:=radial(a+(1. if j%2 else -1.)*rng.randf_range(.35,1.5))
			var out:=from+ray*rng.randf_range(.5,1.12)+up*rng.randf_range(-.12,.82)
			var mid:=from.lerp(out,.5)+up*rng.randf_range(-.04,.14)+ray.cross(up)*rng.randf_range(-.1,.1)
			trunk.limb([from,mid,out],[.030,.019,.005],5,tone,false)
			for k in 5:
				var base:=mid.lerp(out,k/4.)
				var spin:=radial(a+j*1.77+k*2.4+rng.randf())
				var size:=rng.randf_range(.78,1.26)
				var axis:=(spin*.86+ray*.42+up*rng.randf_range(-.42,.72)).normalized()
				var span:=(axis.cross(up).normalized()+up*rng.randf_range(-.75,.75)).normalized()*size*.33
				var end:=base+axis*size
				var open:=clampf(end.distance_to(heart)/3.3,0.,1.)
				var hue:=rng.randf_range(.25,.75)
				crown.card(base,end,span,leafy(false),heart,Color(clampf(hue,0,1),.30+.70*open*open,0.,.9),.24,.07,2)

# Trailing growth for the cliffs. Hangs from the origin.
func vine()->Mesh:
	var stems=B.new()
	var leaves=B.new()
	for i in 7:
		var x:=(i-3)*.27+rng.randf_range(-.1,.1)
		var drop:=rng.randf_range(1.5,4.4)
		var line:=[]
		for j in 5:line.append(Vector3(x+.1*sin(j*1.7+i),.12-drop*j/4.,.16+.13*sin(j*.9+i)-.05*j))
		stems.limb(line,[.017,.015,.012,.009,.003],5,Color(.55,.49,.40),i%2==0)
		var n:=int(drop*4.2)
		for j in n:
			var t:=(j+rng.randf())/n
			var from:Vector3=line[mini(3,int(t*4.))].lerp(line[mini(3,int(t*4.))+1],fmod(t*4.,1.))
			var size:=rng.randf_range(.38,.66)*(1.-.35*t)
			var axis:=Vector3(rng.randf_range(-.8,.8),-rng.randf_range(.45,1.1),rng.randf_range(.1,.7)).normalized()
			var span:=axis.cross(Vector3.BACK+Vector3.RIGHT*rng.randf_range(-.6,.6)).normalized()*size*.36
			leaves.card(from,from+axis*size,span,leafy(false),from-Vector3.BACK,Color(rng.randf_range(.15,.6),.5+.4*rng.randf(),0.,.5),.2,.08,2)
	var mesh:=ArrayMesh.new()
	stems.attach(mesh,bark)
	leaves.attach(mesh,leaf)
	return mesh

# Crossed boughs stand in for whole conifers on the mountains.
func distant()->Mesh:
	var data=B.new()
	for i in 3:
		var side:=radial(i*PI/3.+.2)
		var out:=side.cross(Vector3.UP)
		var win:=leafy(true)
		var k:int=data.vertices.size()
		var tone:=Color(rng.randf_range(.3,.6),.70,1.,0.)
		for j in 4:
			var t:=j/3.
			for edge in [-1.,1.]:
				var p:Vector3=side*edge*[2.5,1.95,1.15,.16][j]+Vector3.UP*[0.4,4.,8.2,12.][j]
				data.point(p,(side*edge*.7+out*.4*(1. if i%2 else -1.)+Vector3.UP*.75).normalized(),win.position+win.size*Vector2(.5+.5*edge,1.-t*.96),tone)
			if j:data.quad(k+j*2-2,k+j*2-1,k+j*2,k+j*2+1)
	var mesh:=ArrayMesh.new()
	data.attach(mesh,leaf)
	return mesh

func shrub()->Mesh:
	var stems=B.new()
	var leaves=B.new()
	var up:=Vector3.UP
	for i in 13:
		var d:=radial(i*2.4+rng.randf()*.5)
		var end:=d*rng.randf_range(.30,.85)+up*rng.randf_range(.55,1.23)
		var mid:=end*.45+up*.16+radial(i)*.05
		stems.limb([Vector3.DOWN*.13,mid,end],[.024,.014,.003],6,Color(.58,.51,.43),i%3==0)
		for j in 6:
			var dir:=(radial(i*2.4+j*1.71)*.8+d*.4).normalized()
			var from:=mid.lerp(end,j/5.)
			var size:=rng.randf_range(.44,.72)
			var axis:=(dir+up*rng.randf_range(-.18,.8)).normalized()
			var span:=(axis.cross(up).normalized()+up*rng.randf_range(-.8,.8)).normalized()*size*.34
			var hue:=rng.randf_range(.2,.7)
			leaves.card(from,from+axis*size,span,leafy(false),up*.25,Color(hue,.34+.66*clampf(from.length()/1.2,0,1),0.,.9),.22,.08,2)
	var mesh:=ArrayMesh.new()
	stems.attach(mesh,bark)
	leaves.attach(mesh,leaf)
	shade(mesh,stems,leaves)
	return mesh

func stone()->Mesh:
	var data=B.new()
	data.boulder(Vector3.UP*.37,Vector3(1.1,.85,.94),1.,22)
	data.boulder(Vector3(.71,.17,-.32),Vector3(.59,.46,.56),3.,14)
	var mesh:=ArrayMesh.new()
	data.attach(mesh,rock)
	return mesh

func log_mesh()->Mesh:
	var mesh:=ArrayMesh.new()
	var wood=B.new()
	var pale:=Color(.89,.77,.66)
	wood.limb([Vector3(-2,.21,0),Vector3(-.87,.25,.04),Vector3(.3,.28,0),Vector3(2,.32,0)],[.31,.30,.27,.19],20,pale)
	for i in 7:
		var p:=Vector3(rng.randf_range(-1.72,1.82),.25,.03)
		var dir:=Vector3(.43,rng.randf(),rng.randf()-.5)
		wood.limb([p,p+dir*.44,p+dir*.72],[.105,.046,.02],7,pale)
	for sign_x in [-1,1]:
		var p:=Vector3(sign_x*2,.265+sign_x*.055,0)
		var radius:=.185 if sign_x>0 else .303
		wood.limb([p,p+Vector3.RIGHT*sign_x*.006],[radius,.0001],20,Color(1,.83,.47))
	wood.attach(mesh,bark)
	return mesh

func litter()->Mesh:
	var mesh:=ArrayMesh.new()
	var stones=B.new()
	var sticks=B.new()
	for i in 6:
		var pos:=radial(i*2.4)*rng.randf_range(.09,.62)
		stones.boulder(pos-Vector3.UP*.012,Vector3(.082,.046,.087)*rng.randf_range(.25,1.2),float(i),10)
	for j in 5:
		var p:=radial(j*2.4)*rng.randf_range(.1,.5)
		var dir:=radial(rng.randf()*TAU)
		var span:=rng.randf_range(.12,.34)
		var mid:=p+dir*span+Vector3.UP*rng.randf_range(.012,.03)
		var end:=mid+dir*span*.9+radial(j)*.073
		var thick:=rng.randf_range(.005,.015)
		sticks.limb([p+Vector3.UP*.006,mid,end],[thick,thick*.8,thick*.35],6,Color(.72,.64,.52))
		sticks.limb([mid,mid+radial(j*.78)*.13+Vector3.UP*.02],[thick*.6,.0015],4,Color(.8,.72,.59),false)
	# Curled scanned leaves, then a scatter of paired needles.
	var chips=B.new()
	for j in 30:
		var d:=radial(rng.randf()*TAU)
		var start:=radial(rng.randf()*TAU)*sqrt(rng.randf())*.78+Vector3.UP*rng.randf_range(.006,.02)
		var size:=rng.randf_range(.062,.105)
		var cell:=rng.randi_range(0,15)
		var window:=Rect2(.75+(cell%4)*.0625,.2+(cell/4)*.05,.0625,.05)
		var lift:=Vector3.UP*rng.randf_range(-.004,.03)
		var tone:=rng.randf_range(.62,1.)
		chips.card(start,start+d*size+lift,d.cross(Vector3.UP).normalized()*size*.48+Vector3.UP*rng.randf_range(-.012,.012),window,start-Vector3.UP,Color(tone,tone*.94,tone*.86,.01),rng.randf_range(-.5,.35),rng.randf_range(0.,.13),2)
	for j in 46:
		var d:=radial(rng.randf()*TAU)
		var start:=radial(rng.randf()*TAU)*sqrt(rng.randf())*.8+Vector3.UP*.008
		chips.blade(start,start+d*rng.randf_range(.035,.075),d.cross(Vector3.UP)*.0011,.004,Color("6d4a2b").lerp(Color("9a7a48"),rng.randf()),j%3==0)
	stones.attach(mesh,rock)
	sticks.attach(mesh,bark)
	chips.attach(mesh,grass)
	return mesh

func tuft(c:Color)->Mesh:
	var blades=B.new()
	# Textured sheaves carry the mass. Same footprint and reach as before.
	for i in 5:
		var d:=radial(i*2.399+rng.randf()*.7)
		var side:=d.cross(Vector3.UP).rotated(Vector3.UP,rng.randf_range(-.6,.6))
		var foot:=d*rng.randf_range(.02,.21)-Vector3.UP*.05
		var high:float=[1.158,1.04,.94,1.10,.82][i]
		var tip:=foot+d*rng.randf_range(.06,.27)+Vector3.UP*high
		var tone:=rng.randf_range(.84,1.12)
		blades.card(foot,tip,side*rng.randf_range(.25,.33),plot(i),foot-Vector3.UP*1.4,Color(c.r*tone*.5,c.g*tone*.5,c.b*tone*.5,.45),.16,.03,3,.64)
	# A few free blades catch the light close up.
	for i in 6:
		var d:=radial(i*2.399+.8)
		var foot:=d*rng.randf_range(.025,.30)-Vector3.UP*.055
		var side:=d.cross(Vector3.UP)*rng.randf_range(.0028,.0052)
		var tip:=foot+d*rng.randf_range(.12,.42)+Vector3.UP*rng.randf_range(.55,1.08)
		var tone:=Color("646b45").lerp(Color("a89d72"),rng.randf()*.8)*c
		tone.a=1.
		var k:int=blades.vertices.size()
		# Two of them have snapped, and the end hangs over the break.
		var crack:=.5 if i==1 else .75 if i==4 else 1.
		var crease:=foot.lerp(tip,crack)+(Vector3.UP*.07-d*.13)*4.*crack*(1.-crack)
		if crack<1.:tip=crease+d.rotated(Vector3.UP,twist.randf_range(-1.,1.))*.24+Vector3.DOWN*twist.randf_range(.02,.2)
		for j in 4:
			var t:=j/4.
			var p:=foot.lerp(tip,t)-d*.13*(4.*t*(1.-t))+Vector3.UP*.07*(4.*t*(1.-t))
			if crack<1.:p=foot.lerp(crease,t/crack) if t<=crack else crease.lerp(tip,(t-crack)/(1.-crack))
			for edge in [-1.,1.]:
				blades.point(p+side*edge*(1.-t*.55),(d*.3+Vector3.UP+side.normalized()*.4*edge).normalized(),Vector2(.5+.5*edge,t),tone.darkened(.5*(1.-t)))
		blades.point(tip,(d*.45+Vector3.UP).normalized(),Vector2(.5,1.),tone.lightened(.08))
		for j in 3:blades.near.append_array(PackedInt32Array([k+j*2,k+j*2+2,k+j*2+1,k+j*2+2,k+j*2+3,k+j*2+1]))
		blades.near.append_array(PackedInt32Array([k+6,k+8,k+7]))
		blades.half.append_array(PackedInt32Array([k,k+4,k+1,k+4,k+5,k+1,k+4,k+8,k+5]))
	var mesh:=ArrayMesh.new()
	blades.attach(mesh,grass,.022,.010)
	return mesh

func fern(c:Color)->Mesh:
	var data=B.new()
	for n in 11:
		var dir:=radial(n*2.4+rng.randf()*.3)
		var size:=rng.randf_range(.72,1.12)
		var side:=dir.cross(Vector3.UP).rotated(dir,rng.randf_range(-.3,.3))
		var tone:=rng.randf_range(.72,1.1)
		var steep:=rng.randf_range(.35,.8)
		data.card(dir*.05-Vector3.UP*.03,dir*.78*size+Vector3.UP*steep*size*.72,side*.235*size,herb(5 if n%6==5 else 4),Vector3.DOWN*.7,Color(c.r*tone*.5,c.g*tone*.5,c.b*tone*.5,.45),.2,.30,6)
	var mesh:=ArrayMesh.new()
	data.attach(mesh,grass,.035,.014)
	return mesh

func flowers()->Mesh:
	var data=B.new()
	# Old numbers drawn as before, so the plants that follow keep their shape.
	for i in 6*23:rng.randf()
	for i in 6:
		# A bent, leafy stem with one head: a nodding bud, an open flower or a spent one.
		var d:=radial(i*2.4+twist.randf()*.8)
		var side:=d.cross(Vector3.UP)
		var root:=d*twist.randf_range(.06,.2)+Vector3.DOWN*.03
		var high:=twist.randf_range(.34,.70)
		var age:float=[1.,.55,0.,.8,.5,.25][i]
		var knee:=root+d*high*.10+side*twist.randf_range(-.05,.05)+Vector3.UP*high*.55
		var top:=knee+d*high*twist.randf_range(.12,.30)+side*twist.randf_range(-.08,.08)+Vector3.UP*high*.45
		var green:=Color("5f6f3a").lerp(Color("7c8450"),twist.randf())
		for axis in [side,d]:
			data.blade(root,knee,axis*.0052,0.,green.darkened(.12))
			data.blade(knee,top,axis*.0042,.006,green)
		# Broad leaves round the foot, smaller ones up the stem.
		for j in 6:
			var low:bool=j<3
			var base:=root.lerp(knee,.06) if low else root.lerp(knee,.35+.3*(j-3)) if j<5 else knee.lerp(top,.35)
			var dir:=radial(j*2.39+i+twist.randf()*.5)
			var reach:=twist.randf_range(.12,.2) if low else twist.randf_range(.06,.11)
			data.blade(base,base+dir*reach+Vector3.UP*reach*twist.randf_range(.1,.6),dir.cross(Vector3.UP)*reach*.19,reach*.22,green.darkened(twist.randf()*.22),j%2==0)
		# The head looks outward and up, or hangs when it is young or old.
		var rise:float=[.35,1.,.75,.9,1.,.5][i]
		var face:Vector3=(Vector3.UP*rise+d*twist.randf_range(.35,.95)+side*twist.randf_range(-.5,.5)).normalized()
		var across:Vector3=face.cross(side).normalized()
		var over:Vector3=face.cross(across)
		var size:=lerpf(.017,.034,sin(PI*clampf(age,.12,.86)))*twist.randf_range(.85,1.2)
		# Flat when open, closed round the heart in a bud, folded back when spent.
		var cup:=lerpf(1.7,-.75,age)
		var tint:=Color("d8d2bb").darkened(.05+.30*absf(age-.55))
		for j in 8:
			var turn:=j*TAU/8.+twist.randf_range(-.12,.12)
			var ray:Vector3=across*cos(turn)+over*sin(turn)
			var tip:Vector3=top+(ray+face*cup).normalized()*size*twist.randf_range(.82,1.1)
			data.blade(top+ray*.003,tip,face.cross(ray)*size*.30,size*.16,Color(tint,.9),j%2==0)
		var heart:=Color("8a6a30").darkened(.35*age)
		for axis in [across,over]:data.blade(top-axis*size*.3+face*.002,top+axis*size*.3+face*.002,face.cross(axis)*size*.26,size*.12,heart)
		data.blade(top-face*size*.42,top,across*size*.2,0.,green.darkened(.2),false)
	var mesh:=ArrayMesh.new()
	data.attach(mesh,grass,.032)
	return mesh

# Tall yellow field flowers: leafy stems under a loose head of small petals.
# Broad petals stay on in the distance, so the field keeps its colour.
func golden()->Mesh:
	var data=B.new()
	for i in 7:
		var root:=radial(i*2.4)*rng.randf_range(.05,.25)-Vector3.UP*.04
		var top:=root*1.35+Vector3.UP*rng.randf_range(.86,1.17)
		var stem:=Color("6f8240").darkened(rng.randf()*.2)
		for axis in [Vector3.RIGHT,Vector3.BACK]:data.blade(root,top,axis*.0045,0.,stem)
		for j in 5:
			var base:=root.lerp(top,.12+j*.14)
			var dir:=radial(j*2.39+i)
			data.blade(base,base+dir*rng.randf_range(.13,.21)+Vector3.UP*.05,dir.cross(Vector3.UP)*.032,.03,Color("5f7a35").lightened(.08*rng.randf()),j%2==0)
		var tint:=Color("cfa524").lerp(Color("dfc03c"),rng.randf())
		for j in 17:
			var ray:=radial(j*2.39996+i)
			var from:=top+Vector3.DOWN*(j*.013)+ray*(.008+.0025*j)
			var out:=ray*rng.randf_range(.026,.046)+Vector3.UP*rng.randf_range(.0,.03)
			data.blade(from,from+out,ray.cross(Vector3.UP)*rng.randf_range(.011,.017),.006,Color(tint.darkened(.16*rng.randf()),.8),j%3==0)
	# The crop hid people as well as ever, so it stands at its old height.
	for i in data.vertices.size():data.vertices[i].y/=STATURE
	var mesh:=ArrayMesh.new()
	data.attach(mesh,grass,.026,.012)
	return mesh

# Leafy herbs and seeded stems fill the gap in scale between grass and shrubs.
func bracken(c:Color)->Mesh:
	var data=B.new()
	for j in 9:
		var dir:=radial(j*2.4)
		var side:=dir.cross(Vector3.UP).rotated(Vector3.UP,rng.randf_range(-.4,.4))
		var root:=dir*rng.randf_range(.04,.25)+Vector3.DOWN*.032
		var high:=rng.randf_range(.36,.74)
		var tile:=6
		if j%4==0:tile=15;high*=1.42
		elif j%3==0:tile=11
		var tone:=rng.randf_range(.76,1.12)
		var top:=root+dir*rng.randf_range(.1,.36)+Vector3.UP*high
		data.card(root,top,side*high*.42,herb(tile),Vector3.DOWN*.5,Color(c.r*tone*.5,c.g*tone*.5,c.b*tone*.5,.45),.18,.05,3,.64)
	var mesh:=ArrayMesh.new()
	data.attach(mesh,grass,.03,.012)
	return mesh
