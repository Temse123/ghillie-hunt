extends RefCounted
# Build shared meshes once, with two more index buffers for distant groups. The
# middle one keeps every card, blade and twig and only spends fewer triangles.
var vertices:=PackedVector3Array()
var normals:=PackedVector3Array()
var uv:=PackedVector2Array()
var colors:=PackedColorArray()
var near:=PackedInt32Array()
var half:=PackedInt32Array()
var far:=PackedInt32Array()

func point(p:Vector3,n:Vector3,t:Vector2,c:Color)->void:
	vertices.append(p)
	normals.append(n)
	uv.append(t)
	colors.append(c)

# The same plant for the shadow map alone: every card laid flat, thinner twigs.
func cast(mesh:ArrayMesh,mat:Material,flat:bool)->void:
	var a:=[]
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=vertices;a[Mesh.ARRAY_NORMAL]=normals
	a[Mesh.ARRAY_TEX_UV]=uv;a[Mesh.ARRAY_COLOR]=colors
	a[Mesh.ARRAY_INDEX]=far if flat else half
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[],{} if flat or far.is_empty() else {.05:far})
	mesh.surface_set_material(mesh.get_surface_count()-1,mat)

func quad(a:int,b:int,c:int,d:int,keep:bool=true)->void:
	var idx:=PackedInt32Array([a,b,c,b,d,c])
	near.append_array(idx);half.append_array(idx)
	if keep:far.append_array(idx)

func attach(mesh:ArrayMesh,mat:Material,threshold:float=.06,between:float=.02)->void:
	var a:=[]
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=vertices
	a[Mesh.ARRAY_NORMAL]=normals
	a[Mesh.ARRAY_TEX_UV]=uv
	a[Mesh.ARRAY_COLOR]=colors
	a[Mesh.ARRAY_INDEX]=near
	var lod:={}
	if half.size()<near.size() and half.size()>far.size():lod[between]=half
	if !far.is_empty() and far.size()<near.size():lod[threshold]=far
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[],lod)
	mesh.surface_set_material(mesh.get_surface_count()-1,mat)

func limb(line:Array,radii:Array,sides:int,dye:Color,keep:bool=true)->void:
	var height:=0.
	var start:=vertices.size()
	var right:=Vector3.ZERO
	var repeats:=maxf(1.,roundf(radii[0]*4.))
	for i in line.size():
		var axis:Vector3=(line[mini(i+1,line.size()-1)]-line[maxi(i-1,0)]).normalized()
		if i==0:right=axis.cross(Vector3.BACK if absf(axis.z)<.92 else Vector3.RIGHT).normalized()
		else:
			right=(right-axis*right.dot(axis)).normalized()
			height+=line[i].distance_to(line[i-1])
		var front:=axis.cross(right)
		for j in sides+1:
			var u:=float(j)/sides
			var angle:=TAU*u
			var r:=1.+.055*sin(angle*3.+height*.8)+.033*cos(angle*7.+height*2.)
			var radial:=cos(angle)*right+sin(angle)*front
			var tone:=dye*(.86+.14*r)
			tone.a=1.
			point(line[i]+radial*radii[i]*r,(radial+axis*.048).normalized(),Vector2(u*repeats,-height*.38),tone)
			if j>0 and i>0:
				var k:=start+i*(sides+1)+j
				near.append_array(PackedInt32Array([k-sides-2,k-1,k-sides-1,k-1,k,k-sides-1]))
	tube(half,start,line.size(),sides,maxi(3,ceili(sides*.5)))
	if keep:tube(far,start,line.size(),sides,maxi(3,ceili(sides*.25)))

# The same tube on fewer of its own columns.
func tube(list:PackedInt32Array,start:int,rows:int,sides:int,columns:int)->void:
	for i in range(1,rows):
		var low:=start+(i-1)*(sides+1)
		var high:=low+sides+1
		for q in columns:
			var a:=roundi(float(q)*sides/columns)
			var b:=roundi(float(q+1)*sides/columns)
			list.append_array(PackedInt32Array([low+a,high+a,low+b,high+a,high+b,low+b]))

# A bent, folded cutout with its stem at `a`. Three columns give the card a
# ridge, so it keeps some volume when seen from the side. `heart` is the centre
# of the plant's mass: normals lean away from it for soft, rounded shading.
# Colour holds (hue, sky exposure, atlas flag, freedom to move). `foot` narrows the
# lowest edge, picture and all: grass tiles are empty beside the roots.
func card(a:Vector3,b:Vector3,span:Vector3,window:Rect2,heart:Vector3,shade:Color,sag:float=.12,arch:float=.1,rows:int=3,foot:float=1.)->void:
	var k:=vertices.size()
	var face:=span.cross(b-a).normalized()
	if face.dot((a+b)*.5-heart)<0.:face=-face
	var length:=a.distance_to(b)
	var wide:=span.length()
	for i in rows+1:
		var t:=float(i)/rows
		var center:=a.lerp(b,t)+Vector3.UP*arch*length*(4.*t*(1.-t))
		for j in 3:
			var side:=(j-1.)*(foot if i==0 else 1.)
			var p:=center+span*side+(face*-sag*absf(side)*wide)+Vector3.DOWN*sag*.35*wide*absf(side)
			var n:=((p-heart).normalized()*.72+face*.42+Vector3.UP*.22+span/wide*side*.25).normalized()
			point(p,n,window.position+window.size*Vector2(.5+.5*side,1.-t),Color(shade.r,shade.g,shade.b,shade.a*t))
	for i in rows:
		for j in 2:
			var c:=k+i*3+j
			near.append_array(PackedInt32Array([c,c+1,c+3,c+1,c+4,c+3]))
	var top:=k+rows*3
	# Keep the fold along the ridge. Long, arched fronds also keep their bend.
	var stride:=rows if rows<4 else rows/2
	for i in range(0,rows,stride):
		for j in 2:
			var c:=k+i*3+j
			var d:=c+stride*3
			half.append_array(PackedInt32Array([c,c+1,d,c+1,d+1,d]))
	far.append_array(PackedInt32Array([k,k+2,top,k+2,top+2,top]))

func boulder(origin:Vector3,size:Vector3,seed_value:float,steps:int)->void:
	var rings:=steps/2
	var start:=vertices.size()
	for i in rings+1:
		var lat:=PI*(float(i)/rings-.5)
		for j in steps+1:
			var lon:=TAU*float(j)/steps
			var ray:=Vector3(cos(lat)*cos(lon),sin(lat),cos(lat)*sin(lon))
			var radius:=.97+.088*sin(ray.x*5.+ray.y*4.+seed_value)+.086*cos(ray.z*5.-ray.x*3.)+.047*sin(11.*ray.z+ray.y*8.)
			var p:=ray*size*radius
			point(origin+p,(ray/size).normalized(),Vector2(2.*j/steps,1.-float(i)/rings),Color.WHITE)
			if i and j:
				var k:=start+i*(steps+1)+j
				quad(k-steps-2,k-steps-1,k-1,k,false)
				if j%2==0:far.append_array(PackedInt32Array([k-steps-3,k-steps-1,k-2,k-steps-1,k,k-2]))

# Broad at midrib, narrow at both ends. UVs follow the midrib even on curled fragments.
func blade(a:Vector3,b:Vector3,side:Vector3,lift:float,tint:Color,retain:bool=true)->void:
	var k:=vertices.size()
	var along:=(b-a).normalized()
	var n:=side.normalized().cross(along)
	if n.y<0:n=-n
	n=(n+Vector3.UP*.72).normalized()
	var mid:=a.lerp(b,.55)+Vector3.UP*lift
	var fold:=(along.cross(n)).normalized()*.25
	point(a,n,Vector2(.5,0),tint.darkened(.29))
	point(mid-side,n-fold,Vector2(0,.54),tint)
	point(mid+side,n+fold,Vector2(1,.54),tint)
	point(b,n,Vector2(.5,1.),tint.lightened(.05))
	var tri:=PackedInt32Array([k,k+1,k+2,k+1,k+2,k+3])
	near.append_array(tri);half.append_array(tri)
	if retain:far.append_array(tri)
