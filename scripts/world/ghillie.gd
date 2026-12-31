extends RefCounted
# Each row is a weighted mix of tied jute, scrim, local vegetation and net.
const K=preload("res://resources/kit.gd")
const MIX=[
	[0,1,3,4,8,10,11,10,9,14],
	[0,1,2,4,7,10,10,11,12,13],
	[0,1,2,3,5,8,8,9,9,14],
	[1,2,2,3,6,8,8,9,9,9],
	[0,2,4,6,8,10,10,11,11,14],
	[0,0,1,2,3,5,6,10,8,14],
	[0,2,4,5,6,7,8,10,11,15],
	[1,3,4,5,6,7,7,14,14,15],
	[0,1,2,7,8,12,12,12,13,13],
	[1,2,3,5,6,7,8,12,13,15]]
const LENGTH=[1.,1.06,1.22,1.24,1.,.94,.96,1.07,1.10,.92]
static var surface:ShaderMaterial
static var yarns:Dictionary={}
var skin:int
var yarn:bool
var cut:int
var rng:=RandomNumberGenerator.new()
var pos:=PackedVector3Array()
var normals:=PackedVector3Array()
var uv:=PackedVector2Array()
var pigment:=PackedColorArray()
var indices:=PackedInt32Array()
var far:=PackedInt32Array()
static var clean_surface:ShaderMaterial
static func cloth(plain:bool=false)->ShaderMaterial:
	if !surface:
		surface=ShaderMaterial.new()
		surface.shader=preload("res://shaders/scrim.gdshader")
		surface.set_shader_parameter("knots",preload("res://assets/pbr/scrim.png"))
		surface.set_shader_parameter("weave",preload("res://assets/pbr/hessian_230_arm_1k.jpg"))
	if !plain:return surface
	if !clean_surface:
		# One-colour leaves take no soil or jute, only their own dye.
		clean_surface=surface.duplicate()
		clean_surface.set_shader_parameter("clean",1.)
	return clean_surface

# One material for each strand suit, because each has its own second colour.
static func thread(suit:int)->ShaderMaterial:
	if !yarns.has(suit):
		var m:=ShaderMaterial.new()
		m.shader=preload("res://shaders/strands.gdshader")
		m.set_shader_parameter("knots",preload("res://assets/pbr/strands.png"))
		for id in air:m.set_shader_parameter(id,air[id])
		m.set_shader_parameter("second",Color(K.ACCENT[suit-K.STRANDS]))
		yarns[suit]=m
	return yarns[suit]
static func weather(id:String,value:float)->void:
	for m in [cloth(),cloth(true)]+yarns.values():m.set_shader_parameter(id,value)
	air[id]=value
static var air:Dictionary={}

func _init(suit:int,variation:int)->void:
	skin=K.limit(suit)
	yarn=K.strand(skin)
	# The one-colour sets share the cut of an earlier suit.
	cut=K.cut(skin)
	rng.seed=13133+cut*2789+variation*613

# Bend and twist a cutout through three rows. Neighboring strands have
# independent directions while the root row stays on the underlying net.
func strand(tile:int,root:Vector3,drop:Vector3,across:Vector3,out:Vector3,dye:Color,freedom:float,keep:bool)->void:
	if yarn:
		hank(7 if tile%3==0 else tile%4,root,drop*1.05,across.normalized()*drop.length()*.34,out,dye,freedom,keep)
		return
	var k:=pos.size()
	var twist:=rng.randf_range(-.56,.56)
	var depth:=drop.length()*rng.randf_range(.067,.18)
	var bend:=rng.randf_range(-.46,.46)
	var tile_uv:=Vector2(tile%4,tile/4)
	for j in 3:
		var t:=j*.5
		var curve:=1.-absf(t*2.-1.)
		var center:=root+drop*t+(out*depth+across*bend)*curve
		var width:=(across+out*twist*across.length()*t)*(.67+t*.41+.23*curve)
		var normal:=(out+Vector3.UP*.16+drop.normalized()*(t-.45)*.24).normalized()
		for e in 2:
			var sign_x:=float(e*2-1)
			pos.append(center+width*sign_x)
			normals.append((normal+across.normalized()*.26*sign_x).normalized())
			uv.append((tile_uv+Vector2(.006+.988*e,.006+t*.988))*.25)
			pigment.append(Color(dye,t*freedom))
	indices.append_array(PackedInt32Array([k,k+1,k+2,k+1,k+3,k+2,k+2,k+3,k+4,k+3,k+5,k+4]))
	if keep:far.append_array(PackedInt32Array([k,k+1,k+4,k+1,k+5,k+4]))

# A lock of yarn. It leaves the net, bows outward and falls back under its own
# weight, with a slow sideways wander so no two locks lie parallel.
func hank(tile:int,root:Vector3,drop:Vector3,across:Vector3,out:Vector3,dye:Color,freedom:float,keep:bool,lift:float=.12)->void:
	var k:=pos.size()
	const ROWS=5
	var reach:=drop.length()
	var depth:=reach*lift*rng.randf_range(.7,1.4)
	var wander:=across*rng.randf_range(-.55,.55)
	var swirl:=rng.randf_range(-.55,.55)
	var cell:=Vector2(tile%4,tile/4)
	# Whatever sticks out sideways sags.
	var sag:=reach*.46*(1.-clampf(absf(drop.y)/maxf(reach,.001),0.,1.))
	var mirror:=rng.randf()<.5
	for j in ROWS:
		var t:=j/float(ROWS-1)
		var center:=root+drop*t+out*depth*sin(t*PI*.86)+wander*sin(t*4.1+swirl*3.)+Vector3.DOWN*sag*t*t
		var width:=(across+out*swirl*across.length()*t)*(.86+.20*t)
		var normal:=(out+Vector3.UP*.22*(1.-t)+drop.normalized()*(t-.5)*.42).normalized()
		for e in 2:
			var s:=float(e*2-1)
			pos.append(center+width*s-out*absf(s)*across.length()*.10)
			normals.append((normal+across.normalized()*.42*s).normalized())
			var u:=1.-e if mirror else float(e)
			uv.append((cell+Vector2(.008+.984*u,.004+t*.988))*Vector2(.25,.5))
			pigment.append(Color(dye,t*freedom))
	for j in ROWS-1:
		var a:=k+j*2
		indices.append_array(PackedInt32Array([a,a+1,a+2,a+1,a+3,a+2]))
	if keep:
		var m:=k+4;var z:=k+ROWS*2-2
		far.append_array(PackedInt32Array([k,k+1,m,k+1,m+1,m,m,m+1,z,m+1,z+1,z]))
func dyed(p:Vector3)->Color:
	# Broad patches of tone, with single locks breaking them up.
	var patch:=sin(p.x*13.+p.y*8.+p.z*11.)+.6*sin(p.z*23.-p.x*9.+p.y*17.+skin)
	var base:=1 if patch<-.5 else 4 if patch<.1 else 2 if patch<.9 else 3
	return K.tint(skin,base).lerp(K.tint(skin,rng.randi_range(1,4)),rng.randf_range(.1,.6)).darkened(rng.randf_range(0.,.12))
func lock(p:Vector3,out:Vector3,side:Vector3,fall:Vector3,size:float,wrap:bool)->void:
	var free:=.30 if wrap else .9
	for i in 3:
		var reach:=size*rng.randf_range(.70,1.22)*(1.32 if !wrap else 1.05)*(1. if i else 1.12)
		var way:=(fall+side*rng.randf_range(-.62,.62)+out*rng.randf_range(-.02,.42)).normalized()
		var tile:=rng.randi_range(0,3) if i==0 else 7 if rng.randf()<.55 else rng.randi_range(4,5) if i==2 else rng.randi_range(0,3)
		hank(tile,p+side*rng.randf_range(-.12,.12)*size+out*.004*i,way*reach,side*reach*rng.randf_range(.26,.36)*(1.4 if wrap else 1.),out,dyed(p) if i else dyed(p).darkened(.22),free,i!=2,.10+.08*i)
	# A few ends work loose and break the outline.
	if rng.randf()<(.16 if wrap else .6):
		var stray:=(fall*.7+out*rng.randf_range(.3,.8)+side*rng.randf_range(-.6,.6)).normalized()
		hank(6,p,stray*size*(1.05 if !wrap else .7),side*size*.34,out,dyed(p).lightened(.06),free,false,.2)

func knot(p:Vector3,out:Vector3,across:Vector3,hang:Vector3,size:float,wrap:bool=false)->void:
	if yarn:
		lock(p,out,across.normalized(),hang,size,wrap)
		return
	var scale_len:=size*float(LENGTH[cut])*rng.randf_range(.75,1.26)
	var patch:=sin(p.x*14.+p.y*9.+p.z*12.)+.57*sin(p.z*28.-p.x*10.+skin)
	var base:=0 if patch<-.98 else 1 if patch<-.08 else 2 if patch<.64 else 3 if patch<1.14 else 4
	var side:=across.normalized()
	var loose:=.33 if wrap else 1.
	for i in 3:
		var tile:int=rng.randi_range(0,3) if i==0 else MIX[cut][rng.randi_range(0,9)]
		var shade:int=base if i==0 else rng.randi_range(0,4)
		var leafy:=tile>=10 and tile<12
		if tile>=10 and tile<14 and cut in [0,1,5,8]:shade=rng.randi_range(1,2)
		var dye:=K.tint(skin,shade).lerp(K.tint(skin,base),rng.randf_range(.34,.61))
		dye=dye.darkened(rng.randf_range(.0,.105))
		var reach:=scale_len*rng.randf_range(.72,1.19)
		var direction:=hang+side*rng.randf_range(-.53,.53)+out*rng.randf_range(.09,.52)
		var width:=rng.randf_range(.103,.190)
		if tile in [8,9]:
			direction+=out*.59
			width=.235
		elif tile>=10 and tile<14:
			direction+=out*.77
			reach*=.61 if leafy else .71
			width=.36
		elif tile>=14:
			width=.246
			reach*=.89
			dye=dye.darkened(.16)
		elif tile>=4:width*=.69
		else:width*=.91
		var root:=p+side*rng.randf_range(-.09,.09)*size
		strand(tile,root,direction.normalized()*reach,side*reach*width,out,dye,loose,i!=1)
		# Finer split tails project past the broad strips at close range.
		if i<2:
			var ends:=scale_len*rng.randf_range(.96,1.47)
			var axis:=(direction+side*rng.randf_range(-.28,.28)).normalized()
			strand(rng.randi_range(0,3),root,axis*ends,side*ends*.052,out,dye.lightened(.05),loose,false)
			# Dry stems and twigs poke free of the outline.
			if rng.randf()<.38 and !wrap:
				var poke:=(out*.75+side*rng.randf_range(-.8,.8)+Vector3.UP*rng.randf_range(-.5,.55)).normalized()
				strand(8+rng.randi_range(0,1),root,poke*scale_len*rng.randf_range(.55,.95),side*scale_len*.10,out,dye if K.plain(skin) else dye.lerp(Color("7d7550"),.4),loose,false)

# A second layer of pinned vegetation, splayed across the hanging jute.
# Keep the stalk close to the cloth and allow the tips to project sideways.
func sprig(root:Vector3,out:Vector3,side:Vector3,reach:float,wrap:bool=false)->void:
	if yarn:
		var way:=(side*rng.randf_range(-.6,.6)+out*.62+Vector3.DOWN*rng.randf_range(.2,.7)).normalized()
		hank(6 if rng.randf()<.5 else 4,root,way*reach*1.1,side*reach*.36,out,dyed(root),.26 if wrap else .9,false,.22)
		return
	var offset:=side*(1. if rng.randf()>.5 else -1.)
	var tile:int=[10,10,8,9,11,10,6,14,12,13][cut]
	var dy:=rng.randf_range(-.55,.15) if wrap else rng.randf_range(-.55,.61)
	var direction:=(offset*.76+out*.64+Vector3.UP*dy).normalized()
	var span:=out.cross(direction).normalized()
	var shade:=K.tint(skin,rng.randi_range(1,4)).lerp(K.tint(skin,2),.34)
	var free:=.26 if wrap else .86
	var stalk:=direction*reach
	var small:=.87 if tile in [10,11] else 1.
	strand(tile,root,stalk*small,span*reach*.34*small,out,shade,free,true)
	var flyaway:=(direction*.5+out*.1+Vector3.DOWN*.58).normalized()
	strand(rng.randi_range(0,3),root+out*.004,flyaway*reach*1.32,side*.081*reach,out,shade.darkened(.11),free,false)
	if cut in [1,2,3,5,8]:
		strand(9 if tile<12 else 13,root,stalk*.86+Vector3.UP*.48*reach,span*reach*.23,out,K.tint(skin,3),free,false)

# Overlapping foliage follows each moving piece. The broad lower leaves
# stay on the distance mesh. Shorter tips hide the edges of adjacent rows.
func spray(root:Vector3,out:Vector3,side:Vector3,fall:Vector3,size:float,compact:bool=false)->void:
	if yarn:
		var way:=(fall.normalized()+side.normalized()*rng.randf_range(-.3,.3)+out*.10).normalized()
		hank(rng.randi_range(0,3),root,way*size*(1.12 if compact else 1.35),side.normalized()*size*.40,out,dyed(root),.26 if compact else .7,true,.10)
		return
	var patch:=sin(root.y*17.+root.x*11.+root.z*15.)+.44*sin(root.z*28.-root.x*24.+skin)
	var shade:=1 if patch<-.45 else 3 if patch>.58 else 2
	if cut in [0,1,5,8] and shade==3:shade=2
	var tone:=K.tint(skin,shade).lerp(K.tint(skin,rng.randi_range(0,4)),.31)
	var length:=size*rng.randf_range(.89,1.12)
	var width:=side.normalized()
	var drift:=rng.randf_range(-.31,.31)
	var base:=(fall+width*drift+out*.13).normalized()
	var free:=.24 if compact else .64
	var tile:=11
	if cut in [2,3]:tile=9 if rng.randf()<.44 else 10
	elif cut==8:tile=12 if rng.randf()<.54 else 11
	elif rng.randf()<.35:tile=10
	strand(tile,root,base*length,width*length*.47,out,tone.darkened(.11),free,true)
	var s:=1. if rng.randf()<.5 else -1.
	var tip:=(fall*.74+width*(drift+.53*s)+out*rng.randf_range(.21,.58)).normalized()
	var accent:int=[10,11,8,9,10,10,11,10,13,11][cut]
	strand(accent,root+out*size*.058,tip*length*.79,width*length*.34,out,tone.lerp(K.tint(skin,rng.randi_range(1,4)),.23),free,false)

func finish(mesh:ArrayMesh)->Mesh:
	if pos.is_empty():return mesh
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=pos;arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_COLOR]=pigment;arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_INDEX]=indices
	var lods:={}
	# Keep the leaf silhouette while dropping split fibres a little sooner.
	if !far.is_empty():lods[.021]=far
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],lods)
	mesh.surface_set_material(mesh.get_surface_count()-1,thread(skin) if yarn else cloth(K.plain(skin)))
	return mesh
