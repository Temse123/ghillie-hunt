extends RefCounted
# Gloved hands. The frame sits at the wrist: fingers toward -Z, back of the hand
# toward +Y and the thumb toward +X on the left (mirrored on the right).
const F=preload("res://scripts/world/forge.gd")
const G=preload("res://scripts/world/ghillie.gd")
const Tailor=preload("res://scripts/movement/tailor.gd")
# Curl in degrees for the three joints of index, middle, ring and little finger,
# then thumb spread, thumb drop and thumb curl.
const LEFT=[
	[[44,48,24],[46,52,26],[50,54,28],[54,56,28],[50,46,16]],
	[[8,14,8],[10,16,10],[14,20,12],[20,24,14],[52,8,8]],
	[[46,40,22],[50,44,24],[54,46,26],[58,48,28],[34,52,30]],
	[[26,20,12],[26,22,12],[28,24,14],[32,28,16],[24,18,12]]]
const RIGHT=[
	[[16,36,20],[72,74,34],[76,76,36],[80,78,38],[22,40,34]],
	[[10,18,10],[14,22,12],[18,24,14],[24,28,16],[44,14,8]],
	[[57,66,36],[62,72,40],[65,73,42],[69,74,44],[23,49,30]],
	[[24,62,38],[72,74,34],[76,76,36],[80,78,38],[22,44,36]],
	[[34,40,22],[46,52,28],[54,60,34],[60,64,36],[40,30,18]]]
# Names of the poses after the resting one, in the order above. flat is the hand
# that reaches or cups, squeeze the finger on the trigger, push the loose hand
# that rides the bolt forward.
const POSES=[["open","hold","flat"],["open","hold","squeeze","push"]]
static var made:=Shelf.new()

static func finger(f:F,base:Vector3,yaw:float,curl:Array,bones:Array,r:float,color:Color,tip:Color,side:float,roll:float=0.)->void:
	var turn:=Basis(Vector3.UP,yaw)*Basis(Vector3.BACK,roll)
	var points:=[base-turn*Vector3(0,0,-.012)]
	var frames:=[turn]
	var at:=base
	var bend:=turn
	var widths:=[r*1.08]
	for j in 3:
		var angle:=deg_to_rad(curl[j])
		# Three rings carry each knuckle round its bend.
		for q in 3:
			var part:=bend*Basis(Vector3.RIGHT,-angle*(q+1)/3.)
			points.append(at+part*Vector3(0,.0016 if q==1 else 0.,-.004*q));frames.append(part)
			widths.append(r*[1.06,.99,.90][j]*(1.05 if q==1 else 1.))
		at=points[-1]
		bend=bend*Basis(Vector3.RIGHT,-angle)
		at+=bend*Vector3(0,0,-bones[j])
		points.append(at-bend*Vector3(0,0,-bones[j]*.38));frames.append(bend);widths.append(r*[.98,.91,.86][j])
	for q in 3:
		points.append(at+bend*Vector3(0,-.001*q,-[.0,.0055,.0085][q]));frames.append(bend);widths.append(r*[.80,.58,.22][q])
	var rings:=[]
	for i in points.size():
		var ring:=F.superellipse(points[i],Vector2(widths[i],widths[i]*.94),2.2,12,frames[i])
		rings.append(ring)
	if side<0.:
		for ring in rings:
			for i in ring.size():ring[i].x=-ring[i].x
			ring.reverse()
	f.finish=F.CANVAS
	f.hull(rings.slice(0,12),color)
	f.finish=F.LEATHER
	f.hull(rings.slice(11),tip)

static func shape(side:float,pose:Array,cloth:Color,leather:Color)->F:
	var f:=glove(side,pose,cloth,leather,false)
	f.step_down(glove(side,pose,cloth,leather,true))
	return f

static func glove(side:float,pose:Array,cloth:Color,leather:Color,coarse:bool)->F:
	var f:=F.new()
	f.coarse=coarse
	f.finish=F.CANVAS
	var rings:=[]
	# Cuff, wrist, heel and the arch across the knuckles.
	for row in [[.058,.0375,.0345,.000],[.040,.0385,.0350,.000],[.036,.0350,.0310,.000],[.012,.0310,.0265,.000],[-.006,.0325,.0245,.000],[-.030,.0415,.0235,-.002],[-.060,.0465,.0205,-.001],[-.086,.0475,.0175,.001],[-.100,.0440,.0140,.001]]:
		rings.append(F.superellipse(Vector3(0,row[3],row[0]),Vector2(row[1],row[2]),2.4,24))
	f.hull(rings.slice(3),cloth)
	f.finish=F.LEATHER
	f.hull(rings.slice(0,4),leather)
	f.add("round",Vector3(0,0,.036),Vector3(.076,.069,.068),leather)
	f.add("round",Vector3(0,.018,-.054),Vector3(.073,.014,.049),cloth)
	for lane in 3:
		f.add("round",Vector3((lane-1)*.021,.024,-.054),Vector3(.006,.004,.032),leather)
	f.finish=F.CANVAS
	# Strap across the back of the wrist.
	f.hull([F.superellipse(Vector3(0,0,.026),Vector2(.0350,.0305),2.4,20),F.superellipse(Vector3(0,0,.025),Vector2(.0365,.0320),2.4,20),F.superellipse(Vector3(0,0,.008),Vector2(.0335,.0290),2.4,20),F.superellipse(Vector3(0,0,.007),Vector2(.0315,.0270),2.4,20)],leather.lightened(.05))
	# Reinforced leather palm and the two stitched edges of the strap.
	for j in 10:
		var a:=.24+j*.267
		for z in [.010,.023]:
			f.add("box",Vector3(cos(a)*.0355,sin(a)*.0321,z),Vector3(.005,.0016,.0016),cloth.lightened(.11),Basis(Vector3.BACK,a-PI*.5))
	f.finish=F.LEATHER
	f.add("round",Vector3(.026*side,-.010,-.034),Vector3(.036,.034,.064),leather,Basis(Vector3.UP,.42*side))
	f.add("round",Vector3(-.026*side,-.010,-.036),Vector3(.030,.026,.070),leather)
	var x:=[.0330,.0112,-.0110,-.0320]
	var forward:=[-.092,-.098,-.094,-.084]
	var size:=[1.,1.08,1.,.82]
	for j in 4:
		var bones:=[.034*size[j],.022*size[j],.017*size[j]]
		finger(f,Vector3(x[j],.001,forward[j]),[-.07,-.015,.035,.09][j],pose[j],bones,[.0118,.0120,.0115,.0102][j],cloth,leather,side)
		# Padded knuckle guard.
		f.finish=F.POLYMER
		f.add("round",Vector3(x[j]*side,.015,forward[j]+.004),Vector3(.021,.014,.028),leather.darkened(.32))
		for k in 3:
			f.add("box",Vector3(x[j]*side,.0215,forward[j]-.001+.005*k),Vector3(.012,.0015,.002),leather)
	var thumb:Array=pose[4]
	finger(f,Vector3(.030,-.006,-.030),-deg_to_rad(thumb[0]),[thumb[1]*.5,thumb[1]*.5,thumb[2]],[.034,.024,.018],.0138,cloth,leather,side,-.75)
	return f

# One mesh for each hand, with its other poses as blend shapes.
static func mesh(i:int,suit:int=0)->ArrayMesh:
	var plain:=Tailor.K.plain(suit)
	var key:=i+(3000+suit*2 if plain else 0)
	if made.has(key):return made.fetch(key)
	var cloth:=Tailor.GLOVE
	var leather:=Tailor.LEATHER
	var side:=1. if i==0 else -1.
	var poses:Array=LEFT if i==0 else RIGHT
	var base:=shape(side,poses[0],cloth,leather)
	if plain:base.dye(suit)
	var result:=ArrayMesh.new()
	result.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_NORMALIZED
	for id in POSES[i]:result.add_blend_shape(id)
	var morphs:=[]
	for j in range(1,poses.size()):
		var f:=shape(side,poses[j],cloth,leather)
		var part:=[]
		part.resize(3)
		part[0]=f.positions;part[1]=f.normals
		morphs.append(part)
	var data:=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=base.positions;data[Mesh.ARRAY_NORMAL]=base.normals
	data[Mesh.ARRAY_COLOR]=base.colors;data[Mesh.ARRAY_INDEX]=base.indices
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,morphs,{.010:base.distant})
	result.surface_set_material(0,F.fabric(plain))
	return made.keep(key,result)

# Keep this layer on the back of the hand, clear of the animated fingers.
static func glove_cover(skin:int,i:int)->Mesh:
	var key:=2000+skin*2+i
	if made.has(key):return made.fetch(key)
	var g:=G.new(skin,60+i)
	for row in 5:
		for j in 5:
			var x:float=(j-2)*.016
			var z:=.044-.024*row
			var root:=Vector3(x,.034-.003*row-.009*absf(x)/.032,z)
			var out:=Vector3(x*17.,1.,0.).normalized()
			g.spray(root,out,Vector3.RIGHT,Vector3.FORWARD+out*.09,.054,true)
	return made.keep(key,g.finish(ArrayMesh.new()))

# First-person sleeve, one unit frame along +Y from the cuff toward the elbow.
static func sleeve(skin:int,i:int,length:float)->Mesh:
	var key:=1000+skin*2+i
	if made.has(key):return made.fetch(key)
	var f:=F.new()
	var g:=G.new(skin,80+i)
	var cloth:=Tailor.FATIGUES
	f.finish=F.RIPSTOP
	f.loft([Vector4(.008,.034,.032,0),Vector4(.026,.046,.044,0),Vector4(.040,.049,.047,0),Vector4(.050,.047,.045,0),
		Vector4(.082,.056,.055,0),Vector4(.11,.054,.052,0),Vector4(.15,.062,.060,0),
		Vector4(length*.8,.080,.074,0),Vector4(length,.081,.077,0),Vector4(length*1.9,.088,.084,0)],cloth,22,.05)
	for row in 9:
		for j in 11:
			var a:=TAU*j/11.+row*2.4
			var axis:=Vector3(cos(a),0.,sin(a))
			var root:=axis*(.050+.0032*row)+Vector3.UP*lerpf(.060,length,(row+g.rng.randf())/9.)
			g.knot(root,axis,Vector3(-axis.z,0,axis.x),Vector3.UP*.75+axis*.30,.098,true)
	# The extended forearm enters the frame as the magazine comes out.
	for row in 17:
		for j in 12:
			var a:=TAU*j/12.+row*2.4
			var axis:=Vector3(cos(a),0.,sin(a))
			var t:=(row+g.rng.randf())/9.
			var p:=axis*lerpf(.048,.09,minf(t,1.))+Vector3.UP*lerpf(.028,length,t)
			g.spray(p,axis,Vector3(-axis.z,0.,axis.x),Vector3.UP+axis*.2,.081+.034*minf(t,1.),true)
	return made.keep(key,g.finish(Tailor.cut(f,skin)))

# Field glasses for the moment they travel to the eyes. Eyepieces toward +Z.
static func binocular()->Mesh:
	if made.has(-1):return made.fetch(-1)
	var f:=F.new()
	var shell:=Color("2f3428")
	var dark:=Color("131514")
	for s in [-1.,1.]:
		var x:float=s*.034
		f.finish=F.RUBBER
		f.lathe([Vector2(.066,.0165),Vector2(.068,.0190),Vector2(.066,.0208),Vector2(.050,.0205),Vector2(.047,.0180)],Vector2(x,0),dark,28)
		f.finish=F.LENS
		f.lathe([Vector2(.0615,.0160),Vector2(.0610,.0160)],Vector2(x,0),Color("0d1c24"),28)
		f.finish=F.POLYMER
		f.lathe([Vector2(.047,.0170),Vector2(.040,.0185),Vector2(.034,.0185)],Vector2(x,0),dark.lightened(.08),28,14,.0010,.047,.034)
		f.finish=F.RUBBER
		# Prism housing, then the tube flaring to the objective.
		f.hull([[.036,.0205,.0200],[.030,.0245,.0235],[-.006,.0250,.0240],[-.016,.0225,.0220],[-.060,.0235,.0235],[-.084,.0275,.0275],[-.112,.0282,.0282],[-.115,.0262,.0262]].map(func(r):return F.superellipse(Vector3(x+s*.004,0.,r[0]),Vector2(r[1],r[2]),2.5,24)),shell)
		for j in 5:f.add("round",Vector3(x+s*.0275,-.012+.006*j,-.040),Vector3(.005,.0032,.050),shell.darkened(.25))
		f.finish=F.LENS
		f.lathe([Vector2(-.113,.0240),Vector2(-.1155,.0240)],Vector2(x+s*.004,0),Color("12303a"),28)
	# Bridge, hinge and focus wheel.
	f.finish=F.POLYMER
	f.carve([[.020,.006,.018,.0095],[.012,.006,.021,.0115],[-.006,.006,.021,.0115],[-.014,.006,.018,.0095]],shell.darkened(.2),3.,18)
	f.carve([[-.052,.004,.016,.0070],[-.070,.004,.016,.0070]],shell.darkened(.2),3.,18)
	f.lathe([Vector2(.036,.0088),Vector2(.034,.0100),Vector2(.018,.0100),Vector2(.016,.0088)],Vector2(0.,.010),dark,28,14,.0012,.034,.018)
	return made.keep(-1,f.bake(F.fabric()))
