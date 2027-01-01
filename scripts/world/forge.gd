class_name Forge
extends RefCounted
# Procedural mesh builder. Bake shapes once, then instance the resulting surfaces.
static var primitives:Dictionary={}
static var paint:StandardMaterial3D
static var kit_surface:ShaderMaterial
static var plain_surface:ShaderMaterial
static var outdoor_surface:ShaderMaterial
# Material codes occupy vertex alpha on the opaque equipment pass.
const CANVAS=.9
const RIPSTOP=.94
const LEATHER=.83
const RUBBER=.75
const POLYMER=.68
const ANODIZED=.64
const STEEL=.6
const WALNUT=.53
# Metal and furniture painted to match a suit, worn back at the edges.
const PAINT=.48
const LENS=.4
const NET=.3
var finish:=1.
# Distance version: half the sides on every ring and no fittings under 3 cm.
var coarse:=false
var distant:=PackedInt32Array()
static func fabric(plain:bool=false)->ShaderMaterial:
	if !kit_surface:
		kit_surface=ShaderMaterial.new()
		kit_surface.shader=preload("res://shaders/equipment.gdshader")
		var textures=preload("res://scripts/world/materials.gd")
		textures.pbr(kit_surface,"cloth","hessian_230","1k")
		textures.pbr(kit_surface,"timber","dark_wood","1k")
		textures.pbr(kit_surface,"steel","rusty_iron_02","1k")
	if !plain:return kit_surface
	if !plain_surface:
		# The one-colour suits take no soil, jute or warm leather tint.
		plain_surface=kit_surface.duplicate()
		plain_surface.set_shader_parameter("clean",1.)
	return plain_surface

# Buildings, posts and bales. The same material, but snow settles on it.
# A finish of SHELTERED keeps floors and furniture under a roof clear.
const SHELTERED=.975
static func siding()->ShaderMaterial:
	if !outdoor_surface:
		outdoor_surface=fabric().duplicate()
		outdoor_surface.set_shader_parameter("settle",1.)
	return outdoor_surface

static func weather(id:String,value:float)->void:
	for m in [fabric(),fabric(true),siding()]:m.set_shader_parameter(id,value)

# Dye every part to match a suit. Rifles also trade gloss for matt paint.
func dye(skin:int,matt:bool=false)->void:
	for i in colors.size():
		var c:=colors[i]
		if c.a>.35 and c.a<.45:continue
		c=Kit.coat(skin,c)
		if matt and c.a>.51 and c.a<.71:c.a=PAINT
		colors[i]=c

var positions:=PackedVector3Array()
var normals:=PackedVector3Array()
var colors:=PackedColorArray()
var indices:=PackedInt32Array()

static func mat()->StandardMaterial3D:
	if !paint:
		paint=StandardMaterial3D.new()
		paint.vertex_color_use_as_albedo=true
		paint.roughness=.88
		paint.vertex_color_is_srgb=true
		paint.cull_mode=BaseMaterial3D.CULL_DISABLED
	return paint

func add(form:String,pos:Vector3,size:Vector3,color:Color,basis:Basis=Basis.IDENTITY)->void:
	if coarse and maxf(size.x,maxf(size.y,size.z))<.03:return
	if !primitives.has(form):
		var shape
		match form:
			"box":shape=BoxMesh.new()
			"ball","round":
				shape=SphereMesh.new()
				shape.height=1.0;shape.radius=.5
				shape.radial_segments=12 if form=="ball" else 18
				shape.rings=6 if form=="ball" else 9
			_:
				shape=CylinderMesh.new()
				shape.height=1.0
				shape.radial_segments=32 if form=="metal" else 14
				shape.rings=0
				shape.top_radius=0.0 if form=="cone" else .29 if form=="stem" else .5
		primitives[form]=shape.get_mesh_arrays()
	var data:Array=primitives[form]
	var offset:=positions.size()
	var v:PackedVector3Array=data[0]
	var n:PackedVector3Array=data[1]
	for j in v.size():
		positions.append(pos+basis*(v[j]*size))
		normals.append((basis*(n[j]/size)).normalized())
		colors.append(Color(color,finish))
	for idx in data[Mesh.ARRAY_INDEX]:indices.append(idx+offset)

func rod(a:Vector3,b:Vector3,width:float,color:Color,form:String="tube")->void:
	var axis:=(b-a).normalized()
	var side:=axis.cross(Vector3.BACK if absf(axis.z)<.92 else Vector3.RIGHT).normalized()
	add(form,(a+b)*.5,Vector3(width,a.distance_to(b),width),color,Basis(side,axis,side.cross(axis)))

# Joined horizontal rings (height, lateral and depth radii, depth offset).
# The ring slopes give smooth normals across the folds and rolled edges.
func loft(profile:Array,dye:Color,sides:int=20,fold:float=0.,frame:Transform3D=Transform3D.IDENTITY)->void:
	var start:=positions.size()
	for i in profile.size():
		var ring:Vector4=profile[i]
		var slope:Vector4=profile[mini(profile.size()-1,i+1)]-profile[maxi(0,i-1)]
		for j in sides:
			var a:=TAU*j/sides
			var c:=cos(a)
			var s:=sin(a)
			var pleat:=.57*sin(a*5.+ring.x*17.)+.43*sin(a*9.-ring.x*21.)
			var scale_r:=1.+pleat*fold
			var point:=Vector3(c*ring.y*scale_r,ring.x,ring.w+s*ring.z*scale_r)
			var n:=Vector3(c*ring.z,0,s*ring.y)
			n.y=-(n.x*c*slope.y+n.z*(slope.w+s*slope.z))/maxf(slope.x,.0001)
			n=n.normalized()+Vector3(-s,0,c)*fold*2.*cos(a*5.+ring.x*17.)
			positions.append(frame*point)
			normals.append((frame.basis*n).normalized())
			colors.append(Color(dye.darkened(maxf(0.,-pleat*fold*1.55)),finish))
			if i==0:continue
			var k:=start+i*sides+j
			var right:=k+1 if j<sides-1 else k+1-sides
			indices.append_array(PackedInt32Array([k-sides,right-sides,k,right-sides,right,k]))

# Skin a stack of equally sized rings. Edges sharper than about 35 degrees stay
# crisp and everything else is smoothed, so one call makes turned steel, milled
# blocks and fingers. Rings run toward -Z, points anticlockwise seen from +Z.
func hull(rings:Array,color:Color,caps:bool=true,closed:bool=true)->void:
	if coarse and closed and rings[0].size()>=8 and rings[0].size()%2==0:
		rings=rings.map(func(ring):
			var half:=PackedVector3Array()
			for j in range(0,ring.size(),2):half.append(ring[j])
			return half)
	var n:int=rings[0].size()
	var spans:=n if closed else n-1
	var faces:Array=[]
	for i in rings.size()-1:
		var a:PackedVector3Array=rings[i]
		var b:PackedVector3Array=rings[i+1]
		var row:=PackedVector3Array()
		for j in spans:
			var k:=(j+1)%n
			# Diagonals keep the normal valid where one edge has collapsed.
			row.append((b[k]-a[j]).cross(a[k]-b[j]).normalized())
		faces.append(row)
	for i in rings.size()-1:
		var a:PackedVector3Array=rings[i]
		var b:PackedVector3Array=rings[i+1]
		var row:PackedVector3Array=faces[i]
		for j in spans:
			var k:=(j+1)%n
			var own:=row[j]
			var start:=positions.size()
			for q in 4:
				var far:=q>1
				var side:=j+(1 if q%2 else -1)
				var total:=own
				var across:=own
				if closed or side>=0 and side<spans:
					var beside:=row[posmod(side,spans)]
					if beside.dot(own)>.80:total+=beside
				var next:=i+(1 if far else -1)
				if next>=0 and next<faces.size():
					across=faces[next][j]
					if across.dot(own)>.80:total+=across
				positions.append((b if far else a)[k if q%2 else j])
				normals.append(total.normalized())
				colors.append(Color(color,finish))
			indices.append_array(PackedInt32Array([start,start+1,start+2,start+1,start+3,start+2]))
	if !caps:return
	for e in 2:
		var ring:PackedVector3Array=rings[0 if e==0 else -1]
		var center:=Vector3.ZERO
		for v in ring:center+=v/n
		var out:=(ring[0]-center).cross(ring[n/4]-center).normalized()*(1. if e==0 else -1.)
		var start:=positions.size()
		positions.append(center);normals.append(out);colors.append(Color(color,finish))
		for v in ring:positions.append(v);normals.append(out);colors.append(Color(color,finish))
		for j in n:
			var a:=start+1+j
			var b:=start+1+(j+1)%n
			indices.append_array(PackedInt32Array([start,a,b] if e==1 else [start,b,a]))

static func superellipse(center:Vector3,half:Vector2,power:float,sides:int,frame:Basis=Basis.IDENTITY)->PackedVector3Array:
	var ring:=PackedVector3Array()
	for j in sides:
		var a:=TAU*(j+.5)/sides
		var c:=cos(a)
		var s:=sin(a)
		ring.append(center+frame*Vector3(half.x*signf(c)*pow(absf(c),2./power),half.y*signf(s)*pow(absf(s),2./power),0.))
	return ring

# Turned part about a line parallel to Z. Rows are Vector2(z, radius).
func lathe(rows:Array,at:Vector2,color:Color,sides:int=28,flutes:int=0,depth:float=0.,from:float=0.,to:float=0.)->void:
	var rings:=[]
	for row in rows:
		var ring:=PackedVector3Array()
		var cut:=depth if flutes and row.x<=from and row.x>=to else 0.
		for j in sides:
			var a:=TAU*j/sides
			var r:float=row.y-cut*pow(maxf(0.,cos(a*flutes)),.7)
			ring.append(Vector3(at.x+cos(a)*r,at.y+sin(a)*r,row.x))
		rings.append(ring)
	hull(rings,color)

# Milled or carved part. Rows are [z, center y, half width, half height].
func carve(rows:Array,color:Color,power:float=2.6,sides:int=24)->void:
	var rings:=[]
	for row in rows:rings.append(superellipse(Vector3(0,row[1],row[0]),Vector2(row[2],row[3]),row[4] if row.size()>4 else power,sides))
	hull(rings,color)

# Tube swept along points, with one half width and depth for each point.
func sweep(points:Array,sizes:Array,color:Color,power:float=2.,sides:int=12,side:Vector3=Vector3.RIGHT)->void:
	var rings:=[]
	for i in points.size():
		var axis:Vector3=(points[mini(i+1,points.size()-1)]-points[maxi(i-1,0)]).normalized()
		var x:=(side-axis*side.dot(axis)).normalized()
		var size:Vector2=sizes[i] if i<sizes.size() else sizes[-1]
		rings.append(superellipse(points[i],size,power,sides,Basis(x,(-axis).cross(x),-axis)))
	hull(rings,color)

func shard(a:Vector3,b:Vector3,c:Vector3,color:Color,tip:float=1.32)->void:
	var start:=positions.size()
	positions.append(a);positions.append(b);positions.append(c)
	var n:=(c-a).cross(b-a).normalized()
	for j in 3:
		normals.append(n)
		colors.append(color.lightened(.07) if j==2 else color)
		indices.append(start+j)

# A frayed strip with a non-uniform bend, anchored root and independently moving tip.
func ribbon(root:Vector3,mid:Vector3,end:Vector3,width:Vector3,twist:Vector3,tint:Color,fray:float)->void:
	var k:=positions.size()
	var tip:=(width+twist)*fray
	positions.append_array(PackedVector3Array([root-width,root+width,mid-width-twist,mid+width+twist,end-tip,end+tip]))
	var n:=width.cross(mid-root).normalized()
	var v:=(width+twist).cross(end-mid).normalized()
	for i in 6:
		var t:float=(i/2)*.5
		normals.append(n.lerp(v,t).normalized())
		colors.append(Color(tint.darkened(.24*(1.-t)),.01+.19*t))
	indices.append_array(PackedInt32Array([k,k+1,k+2,k+1,k+3,k+2,k+2,k+3,k+4,k+3,k+5,k+4]))

# Store a coarse copy beside the full shape, for the renderer to pick by size.
func step_down(low)->void:
	var from:=positions.size()
	positions.append_array(low.positions);normals.append_array(low.normals);colors.append_array(low.colors)
	for i in low.indices:distant.append(i+from)

func bake(material:Material=null,error:float=.014)->ArrayMesh:
	var data:=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=positions;data[Mesh.ARRAY_NORMAL]=normals
	data[Mesh.ARRAY_COLOR]=colors;data[Mesh.ARRAY_INDEX]=indices
	var result:=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,[],{} if distant.is_empty() else {error:distant})
	result.surface_set_material(0,material if material else mat())
	return result

static func instance(parent:Node,mesh:Mesh,pos:Vector3=Vector3.ZERO)->MeshInstance3D:
	var obj:=MeshInstance3D.new()
	obj.mesh=mesh;obj.position=pos
	if kit_surface and mesh.get_surface_count()>0 and mesh.surface_get_material(0) in [kit_surface,plain_surface]:obj.gi_mode=GeometryInstance3D.GI_MODE_DYNAMIC
	parent.add_child(obj)
	return obj

static func group(parent:Node,m:Mesh,transforms:Array,shadows:bool=true)->MultiMeshInstance3D:
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.mesh=m
	mm.instance_count=transforms.size()
	for i in transforms.size():mm.set_instance_transform(i,transforms[i])
	var obj:=MultiMeshInstance3D.new()
	obj.multimesh=mm
	if !shadows:obj.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(obj)
	return obj

# Append one transform in MultiMesh buffer order.
static func pack(data:PackedFloat32Array,t:Transform3D)->void:
	var b:=t.basis
	var o:=t.origin
	data.append(b.x.x);data.append(b.y.x);data.append(b.z.x);data.append(o.x)
	data.append(b.x.y);data.append(b.y.y);data.append(b.z.y);data.append(o.y)
	data.append(b.x.z);data.append(b.y.z);data.append(b.z.z);data.append(o.z)

static func bulk(parent:Node,m:Mesh,data:PackedFloat32Array,shadows:bool=true)->MultiMeshInstance3D:
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.mesh=m
	mm.instance_count=data.size()/12
	mm.buffer=data
	var obj:=MultiMeshInstance3D.new()
	obj.multimesh=mm
	if !shadows:obj.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(obj)
	return obj
