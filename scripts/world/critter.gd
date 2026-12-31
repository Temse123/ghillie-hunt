extends Node3D
# Every animal but the deer: built once from skinned rings, posed by code and
# drawn through shared batches, so a hundred cost no more draw calls than one.
const F=preload("res://scripts/world/forge.gd")
const Herd=preload("res://scripts/world/fauna.gd")
const FUR=1.
# Fur that keeps its colour in snow.
const PELT=.9
const PLUME=.8
const BARE=.5
const FARTHEST=260.
static var made:Dictionary={}
static var pelt:ShaderMaterial
static var plush:ShaderMaterial

# One batch draws one body part of every animal that has it.
class Batch:
	var node:MultiMeshInstance3D
	var mm:MultiMesh
	var n:=0
	var room:=0
	func put(at:Transform3D)->void:
		if n>=room:return
		mm.set_instance_transform(n,at);n+=1

class Pools extends Node3D:
	const RING=7
	const RINGS=16
	var batches:Dictionary={}
	var wanted:Dictionary={}
	var flight:Array=[]
	func _init()->void:top_level=true
	func want(key:String)->void:wanted[key]=wanted.get(key,0)+1
	# Detail 0 has standing fur, 1 is the full shape, 2 the coarse one.
	func batch(key:String,detail:int)->Batch:
		var id:=key+str(detail)
		if batches.has(id):return batches[id]
		var b:=Batch.new()
		b.mm=MultiMesh.new();b.mm.transform_format=MultiMesh.TRANSFORM_3D
		b.mm.mesh=(load("res://scripts/world/critter.gd") as GDScript).mesh(key,detail==2)
		b.room=wanted.get(key,0)+(RING*RINGS*2 if key.begins_with("crow") else 0)
		b.mm.instance_count=b.room;b.mm.visible_instance_count=0
		b.node=MultiMeshInstance3D.new();b.node.multimesh=b.mm;b.node.visible=false
		b.node.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		b.node.custom_aabb=AABB(Vector3(-400,-60,-400),Vector3(800,160,800))
		if detail==0:b.node.material_override=load("res://scripts/world/critter.gd").plush
		if detail==2:b.node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(b.node);batches[id]=b
		return b
	# Shape everything while the map loads, so nothing stalls a match.
	func prepare()->void:
		for key in wanted:
			for detail in 3:batch(key,detail)
	func begin()->void:
		for b in batches.values():b.n=0
	func finish()->void:
		for b in batches.values():
			b.mm.visible_instance_count=b.n
			b.node.visible=b.n>0
	# Crows wheeling over one spot. They drift in from the trees around it,
	# and scatter when they are told to leave.
	func circle(r,clock:float,eye:Vector3,zoom:float)->void:
		var there:=smoothstep(0.,4.,r.age)
		var off:=smoothstep(0.,9.,r.gone)
		var detail:=1 if eye.distance_to(r.mid)*zoom<34. else 2
		if flight.size()!=2:
			flight=[0,0]
			for d in 2:flight[d]=["crow_body","crow_head","crow_wing_l","crow_wing_r"].map(func(k):return batch(k,d+1))
		for i in RING:
			var own:float=fmod(i*.618+r.key*.37,1.)
			var rate:=(.62+.16*own)*(1. if i%3 else -1.)
			var a:=clock*rate+i*TAU/RING
			var wide:=lerpf(46.+20.*own,6.5+5.*own,there)+off*(60.+40.*own)
			var high:=lerpf(9.,15.+4.5*own,there)+1.1*sin(clock*.7+i*1.9)+off*9.
			var at:Vector3=r.mid+Vector3(cos(a)*wide,high,sin(a)*wide)
			var way:=Vector3(-sin(a)*signf(rate),.06*cos(clock*.7+i*1.9),cos(a)*signf(rate))
			if there<1.:way-=Vector3(cos(a),0,sin(a))*(1.-there)*1.2
			if off>0.:way+=Vector3(cos(a),0,sin(a))*off*2.
			# Leans into the turn, beats a few times and glides.
			var basis_v:=Basis.looking_at(way.normalized())*Basis(Vector3.BACK,.42*signf(rate)*(1.-off))
			var beat:=smoothstep(-.1,.5,sin(clock*.9+i*2.3)+(1.-there)+off)
			var body:=Transform3D(basis_v.scaled_local(Vector3.ONE*1.12),at)*Transform3D(Basis.IDENTITY,Vector3(0,-.2,0))
			var flap:=sin(clock*21.+i*1.3)*.62*beat+.14
			var set_v:Array=flight[detail-1]
			set_v[0].put(body)
			set_v[1].put(body*Transform3D(Basis(Vector3.RIGHT,-.22),Vector3(0,.252,-.165)))
			for s in [-1.,1.]:set_v[2 if s<0. else 3].put(body*Transform3D(Basis(Vector3.BACK,s*flap).scaled_local(Vector3(1.5,1.,1.25)),Vector3(s*.052,.248,-.075)))

static func fleece()->ShaderMaterial:
	if !pelt:
		pelt=ShaderMaterial.new();pelt.shader=preload("res://assets/wildlife/beast.gdshader")
		plush=pelt.duplicate()
		var last:=plush
		for j in 5:
			var layer:ShaderMaterial=pelt.duplicate()
			layer.set_shader_parameter("shell",(j+1.)/5.)
			last.next_pass=layer;last=layer
	return pelt

# Fill in between the rows with a curve, so few numbers make a round body.
static func curve(rows:Array,steps:int)->Array:
	var out:=[]
	for i in rows.size()-1:
		for j in steps:
			var t:=float(j)/steps
			var row:=[]
			for c in 4:row.append(cubic_interpolate(rows[i][c],rows[i+1][c],rows[maxi(0,i-1)][c],rows[mini(rows.size()-1,i+2)][c],t))
			row[2]=maxf(row[2],.001);row[3]=maxf(row[3],.001)
			out.append(row)
	out.append(rows[-1])
	return out

static func smooth_tube(f:F,rows:Array,tone:Color,under:Color)->void:
	var rings:=[]
	if !f.coarse:rows=curve(rows,3)
	for i in rows.size():
		var row:Array=rows[i]
		rings.append(F.superellipse(Vector3(0,row[1],row[0]),Vector2(row[2],row[3]),2.05,20))
	var from:=f.positions.size()
	f.hull(rings,tone,false)
	for i in range(from,f.positions.size()):
		var pale:=smoothstep(.25,.8,-f.normals[i].y)
		f.colors[i]=Color(tone.lerp(under,pale),f.finish)


# Two segments and a foot, drawn in one line from the joint at the top.
static func limb(f:F,rows:Array,tones:Array)->void:
	var from:=f.positions.size()
	var points:=[]
	var sizes:=[]
	for row in (rows if f.coarse else curve(rows,3)):
		points.append(Vector3(0,row[0],row[1]));sizes.append(Vector2(row[2],row[3]))
	f.sweep(points,sizes,tones[0],2.,12)
	# The colour runs from the first tone at the top to the last at the foot.
	for i in range(from,f.positions.size()):
		var t:=clampf(inverse_lerp(rows[0][0],rows[-1][0],f.positions[i].y),0.,1.)*(tones.size()-1)
		f.colors[i]=Color(tones[int(t)].lerp(tones[mini(int(t)+1,tones.size()-1)],fmod(t,1.)),f.finish)

static func eyes(f:F,at:Vector3,size:float,tone:=Color("120d09"))->void:
	f.finish=BARE
	for s in [-1.,1.]:f.add("ball",Vector3(s*at.x,at.y,at.z),Vector3(.6,1.,1.)*size,tone)

static func wing(f:F,mirror:float,tone:Color,quill:Color)->void:
	# Spread along +X from the shoulder.
	f.finish=PLUME
	f.sweep([Vector3(0,0,.0)*mirror,Vector3(mirror*.08,.012,-.006),Vector3(mirror*.17,.012,.004),Vector3(mirror*.24,.004,.020),Vector3(mirror*.285,-.004,.040)],[Vector2(.056,.010),Vector2(.066,.009),Vector2(.060,.006),Vector2(.042,.004),Vector2(.010,.002)],tone,2.,14,Vector3.BACK)
	for i in 9:
		var t:=i/8.
		var root:=Vector3(mirror*lerpf(.05,.25,t),.004,.03)
		var out:=Vector3(mirror*lerpf(.02,.085,t),-.006,lerpf(.075,.030,t))
		f.sweep([root,root+out*.6,root+out],[Vector2(.013,.002),Vector2(.0125,.0016),Vector2(.004,.001)],quill.darkened(.12*(i%2)),2.,6)

static func fan(f:F,at:Vector3,length:float,wide:float,tone:Color)->void:
	for i in 5:
		var s:=(i-2)/2.
		f.sweep([at,at+Vector3(s*wide*.5,0,length*.55),at+Vector3(s*wide,-.004,length*(1.-.12*s*s))],[Vector2(.012,.003),Vector2(.017,.0025),Vector2(.009,.0015)],tone.darkened(.05*(i%2)),2.,8)

static func mesh(key:String,coarse:bool=false)->Mesh:
	var id:=key+("~" if coarse else "")
	if made.has(id):return made[id]
	var f:=F.new()
	f.coarse=coarse
	f.finish=FUR
	shape(f,key)
	made[id]=f.bake(fleece())
	return made[id]

static func shape(f:F,key:String)->void:
	var coat:=Color("86725a")
	var pale:=Color("cfc3ad")
	var copper:=Color("9a4a22")
	var rust:=Color("8d5533")
	var sock:=Color("2a211c")
	var bristle:=Color("4a4037")
	var grey:=Color("77736b")
	var red:=Color("7d4629")
	var ink:=Color("1b1c20")
	match key:
		"r_body":
			smooth_tube(f,[[.178,.112,.006,.006],[.170,.114,.030,.034],[.140,.117,.058,.064],[.085,.121,.074,.080],[.020,.124,.074,.080],[-.040,.124,.062,.068],[-.090,.130,.049,.056],[-.128,.142,.036,.042],[-.150,.148,.008,.010]],coat,pale)
			f.add("ball",Vector3(0,.135,.183),Vector3(.046,.050,.044),Color("e9e4d8"))
		"r_head":
			smooth_tube(f,[[.034,.004,.010,.012],[.024,.006,.030,.034],[-.006,.010,.038,.042],[-.042,.008,.036,.039],[-.076,-.002,.026,.029],[-.098,-.009,.016,.019],[-.106,-.010,.004,.005]],coat,pale)
			for s in [-1.,1.]:
				f.finish=FUR
				f.sweep([Vector3(s*.016,.034,.004),Vector3(s*.024,.072,.018),Vector3(s*.031,.112,.036),Vector3(s*.034,.142,.052),Vector3(s*.034,.152,.058)],[Vector2(.009,.006),Vector2(.0165,.0065),Vector2(.0170,.0055),Vector2(.0095,.0045),Vector2(.002,.002)],coat.darkened(.10),2.,12)
				f.sweep([Vector3(s*.018,.044,.000),Vector3(s*.025,.074,.011),Vector3(s*.031,.110,.028),Vector3(s*.034,.136,.044)],[Vector2(.004,.002),Vector2(.0105,.0035),Vector2(.0110,.0035),Vector2(.004,.002)],Color("b98e7c"),2.,8)
				f.finish=BARE
				f.add("ball",Vector3(s*.0335,.016,-.036),Vector3(.011,.019,.019),Color("17100b"))
			f.add("ball",Vector3(0,-.004,-.106),Vector3(.011,.008,.007),Color("4b3a34"))
		"r_fore":
			for s in [-1.,1.]:
				f.sweep([Vector3(s*.028,.02,.012),Vector3(s*.029,-.035,.004),Vector3(s*.029,-.086,-.004),Vector3(s*.029,-.100,-.016),Vector3(s*.029,-.102,-.040)],[Vector2(.020,.022),Vector2(.0145,.0155),Vector2(.0105,.011),Vector2(.0115,.010),Vector2(.0085,.006)],coat.lightened(.06),2.,10)
		"r_hind":
			for s in [-1.,1.]:
				f.add("round",Vector3(s*.050,-.022,.004),Vector3(.066,.128,.132),coat)
				f.sweep([Vector3(s*.056,-.080,.055),Vector3(s*.058,-.098,.030),Vector3(s*.060,-.101,-.030),Vector3(s*.060,-.101,-.070)],[Vector2(.013,.015),Vector2(.0155,.013),Vector2(.0165,.010),Vector2(.0095,.006)],coat.lightened(.10),2.,10)
		"p_body":
			f.finish=PLUME
			smooth_tube(f,[[.205,.232,.008,.006],[.170,.228,.032,.028],[.115,.216,.060,.058],[.045,.205,.078,.080],[-.030,.204,.080,.084],[-.090,.220,.064,.070],[-.130,.245,.042,.048],[-.150,.262,.030,.030]],copper,Color("3b2014"))
			# Long barred tail.
			for i in 7:
				var s:=(i-3)*.012
				f.finish=PLUME
				f.sweep([Vector3(s*.6,.232-absf(s)*.2,.15),Vector3(s*1.4,.242-absf(s)*.4,.34),Vector3(s*2.,.252-absf(s)*.5,.56-absf(s)*3.2),Vector3(s*2.1,.254,.66-absf(s)*5.)],[Vector2(.015,.003),Vector2(.014,.0025),Vector2(.009,.002),Vector2(.002,.001)],Color("a9824f").darkened(.06*(i%2)),2.,8)
		"p_head":
			f.finish=PLUME
			f.sweep([Vector3(0,-.030,.022),Vector3(0,.004,.006)],[Vector2(.040,.040),Vector2(.028,.028)],copper.darkened(.2),2.,14)
			f.sweep([Vector3(0,.004,.006),Vector3(0,.016,.001)],[Vector2(.0275,.0275),Vector2(.0255,.0255)],Color("e6e2d6"),2.,14)
			f.sweep([Vector3(0,.016,.001),Vector3(0,.048,-.010),Vector3(0,.078,-.016)],[Vector2(.0245,.0245),Vector2(.0205,.0215),Vector2(.0205,.0225)],Color("17402f"),2.,14)
			f.add("round",Vector3(0,.090,-.024),Vector3(.044,.045,.056),Color("1a3d34"))
			f.finish=BARE
			for s in [-1.,1.]:
				f.add("ball",Vector3(s*.017,.090,-.033),Vector3(.013,.030,.032),Color("a3201c"))
				f.add("ball",Vector3(s*.0225,.095,-.035),Vector3(.005,.009,.009),Color("e2a83a"))
				f.add("ball",Vector3(s*.0245,.095,-.035),Vector3(.003,.005,.005),Color("0b0906"))
			f.sweep([Vector3(0,.089,-.048),Vector3(0,.086,-.064),Vector3(0,.078,-.076)],[Vector2(.008,.009),Vector2(.0055,.0065),Vector2(.0015,.002)],Color("cfc49a"),2.,8)
		"p_leg":
			f.finish=PLUME
			f.add("round",Vector3(0,-.012,0),Vector3(.036,.066,.044),copper.darkened(.25))
			f.finish=BARE
			f.sweep([Vector3(0,-.035,.004),Vector3(0,-.085,.014),Vector3(0,-.142,.000)],[Vector2(.0062,.0062),Vector2(.0050,.0050),Vector2(.0055,.0055)],Color("7c7565"),2.,8)
			for j in 4:
				var toe:=Vector3([-.022,0.,.022,0.][j],-.146,[-.040,-.052,-.040,.022][j])
				f.sweep([Vector3(0,-.140,0),toe*Vector3(.6,1,.6)+Vector3(0,.003,0),toe],[Vector2(.0045,.0045),Vector2(.0035,.0035),Vector2(.0012,.0012)],Color("7c7565"),2.,6)
		"fox_body":
			f.finish=PELT
			smooth_tube(f,[[.30,.335,.010,.010],[.28,.335,.045,.052],[.20,.330,.074,.086],[.08,.322,.074,.084],[-.05,.315,.080,.100],[-.16,.325,.078,.106],[-.25,.352,.064,.086],[-.33,.395,.048,.060],[-.38,.420,.038,.046],[-.40,.426,.010,.010]],rust,Color("ddd2c0"))
		"fox_head":
			f.finish=PELT
			smooth_tube(f,[[.055,-.012,.022,.024],[.025,.000,.050,.046],[-.030,.008,.058,.049],[-.070,.000,.047,.040],[-.100,-.012,.030,.026],[-.150,-.022,.018,.017],[-.185,-.025,.011,.012],[-.196,-.025,.003,.004]],rust.lightened(.05),Color("e9e2d4"))
			for s in [-1.,1.]:
				f.sweep([Vector3(s*.034,.036,.004),Vector3(s*.042,.072,.012),Vector3(s*.047,.112,.018)],[Vector2(.022,.010),Vector2(.016,.007),Vector2(.002,.002)],sock,2.,10)
				f.sweep([Vector3(s*.034,.040,-.004),Vector3(s*.041,.070,.003),Vector3(s*.045,.100,.011)],[Vector2(.013,.004),Vector2(.010,.004),Vector2(.002,.002)],Color("d8c9b4"),2.,8)
			eyes(f,Vector3(.036,.018,-.068),.017,Color("3a2410"))
			f.add("ball",Vector3(0,-.020,-.194),Vector3(.018,.014,.013),Color("0f0c0b"))
		"fox_tail":
			f.finish=PELT
			f.sweep([Vector3(0,0,-.02),Vector3(0,-.030,.08),Vector3(0,-.085,.20),Vector3(0,-.130,.31)],[Vector2(.020,.020),Vector2(.045,.045),Vector2(.060,.060),Vector2(.046,.046)],rust.darkened(.10),2.,14)
			f.sweep([Vector3(0,-.130,.31),Vector3(0,-.145,.36),Vector3(0,-.150,.40)],[Vector2(.046,.046),Vector2(.030,.030),Vector2(.003,.003)],Color("e4dccd"),2.,14)
		"fox_fu","fox_hu":
			f.finish=PELT
			if key=="fox_fu":limb(f,[[.03,.0,.040,.050],[-.06,.004,.030,.034],[-.155,.0,.019,.021]],[rust,rust,sock.lerp(rust,.3)])
			else:limb(f,[[.04,.0,.044,.072],[-.05,-.010,.036,.050],[-.150,.004,.020,.024]],[rust,rust,rust.darkened(.35)])
		"fox_fl","fox_hl":
			f.finish=PELT
			limb(f,[[.012,.0,.019,.021],[-.08,.002,.0145,.015],[-.140,.0,.015,.016],[-.158,-.012,.017,.012],[-.162,-.034,.012,.007]],[sock.lerp(rust,.2),sock])
		"boar_body":
			f.finish=PELT
			smooth_tube(f,[[.58,.60,.015,.015],[.55,.60,.085,.105],[.43,.58,.145,.175],[.22,.55,.165,.200],[-.03,.56,.175,.228],[-.24,.60,.182,.262],[-.39,.61,.160,.232],[-.51,.585,.122,.176],[-.57,.565,.085,.120],[-.58,.56,.02,.02]],bristle,bristle.darkened(.25))
			# Bristles along the back.
			for i in 34:
				var z:=lerpf(-.47,.30,i/33.)
				var top:=.60+.262*(1.-pow((z+.24)/.74,2.)*.62)
				var tall:=.012+.036*exp(-pow((z+.26)/.30,2.))
				f.sweep([Vector3(0,top-.05,z-.02),Vector3(.008*sin(i*2.4),top+tall*.4,z+.02),Vector3(.02*sin(i*2.4),top+tall,z+.075)],[Vector2(.026,.040),Vector2(.016,.026),Vector2(.002,.003)],bristle.darkened(.30+.12*(i%2)),2.,6)
		"boar_head":
			f.finish=PELT
			smooth_tube(f,[[.09,.01,.10,.14],[.0,.0,.122,.150],[-.12,-.035,.098,.112],[-.24,-.080,.062,.072],[-.36,-.118,.044,.049],[-.41,-.130,.044,.044]],bristle.darkened(.08),bristle.darkened(.2))
			for s in [-1.,1.]:
				f.sweep([Vector3(s*.070,.095,-.085),Vector3(s*.112,.165,-.080),Vector3(s*.130,.235,-.055)],[Vector2(.036,.014),Vector2(.036,.011),Vector2(.004,.003)],bristle.darkened(.3),2.,10)
				f.finish=BARE
				f.sweep([Vector3(s*.040,-.140,-.315),Vector3(s*.060,-.125,-.325),Vector3(s*.064,-.090,-.318)],[Vector2(.0085,.0085),Vector2(.007,.007),Vector2(.0015,.0015)],Color("e6dcc2"),2.,8)
				f.finish=PELT
			eyes(f,Vector3(.078,.018,-.165),.026)
			f.add("round",Vector3(0,-.130,-.414),Vector3(.086,.086,.022),Color("4d3a35"))
			for s in [-1.,1.]:f.add("ball",Vector3(s*.017,-.128,-.425),Vector3(.014,.020,.008),Color("120c0b"))
		"boar_tail":
			f.finish=PELT
			f.sweep([Vector3(0,0,-.02),Vector3(0,-.07,.035),Vector3(0,-.19,.045),Vector3(0,-.25,.050)],[Vector2(.014,.014),Vector2(.010,.010),Vector2(.009,.009),Vector2(.016,.012)],bristle.darkened(.3),2.,8)
		"boar_fu","boar_hu":
			f.finish=PELT
			if key=="boar_fu":limb(f,[[.10,.0,.080,.120],[-.06,.0,.062,.075],[-.225,.0,.037,.042]],[bristle,bristle,bristle.darkened(.35)])
			else:limb(f,[[.10,.0,.085,.150],[-.06,-.015,.068,.095],[-.215,.010,.036,.044]],[bristle,bristle,bristle.darkened(.35)])
		"boar_fl","boar_hl":
			f.finish=PELT
			limb(f,[[.015,.0,.036,.040],[-.10,.004,.026,.029],[-.170,.0,.028,.031]],[bristle.darkened(.35),bristle.darkened(.55)])
			f.finish=BARE
			limb(f,[[-.165,.0,.029,.031],[-.200,-.012,.031,.036],[-.218,-.016,.033,.042]],[Color("191512")])
		"badger_body":
			f.finish=PELT
			smooth_tube(f,[[.36,.205,.012,.012],[.33,.205,.070,.070],[.24,.200,.115,.105],[.10,.195,.130,.115],[-.05,.195,.128,.112],[-.18,.200,.108,.100],[-.27,.205,.080,.080],[-.32,.208,.055,.058],[-.33,.208,.02,.02]],grey,Color("1d1a18"))
		"badger_head":
			f.finish=PELT
			smooth_tube(f,[[.05,.0,.050,.052],[.0,.0,.066,.058],[-.05,-.006,.058,.050],[-.10,-.018,.038,.034],[-.15,-.028,.024,.022],[-.175,-.030,.010,.010]],Color("ece8de"),Color("d9d3c6"))
			# A dark band runs from the nose over each eye to the ear.
			for s in [-1.,1.]:
				f.sweep([Vector3(s*.020,-.012,-.150),Vector3(s*.032,.004,-.105),Vector3(s*.046,.026,-.050),Vector3(s*.054,.034,.0),Vector3(s*.050,.030,.045)],[Vector2(.007,.008),Vector2(.011,.013),Vector2(.015,.017),Vector2(.017,.020),Vector2(.014,.022)],Color("171513"),2.,10)
				f.add("ball",Vector3(s*.060,.046,.012),Vector3(.022,.028,.018),Color("e6e1d6"))
			eyes(f,Vector3(.040,.010,-.088),.011,Color("050404"))
			f.add("ball",Vector3(0,-.028,-.176),Vector3(.022,.017,.014),Color("0e0c0b"))
		"badger_tail":
			f.finish=PELT
			f.sweep([Vector3(0,.0,-.02),Vector3(0,-.020,.06),Vector3(0,-.045,.13)],[Vector2(.030,.026),Vector2(.034,.026),Vector2(.006,.005)],grey.lightened(.15),2.,10)
		"badger_fu","badger_hu":
			f.finish=PELT
			limb(f,[[.03,.0,.050,.062],[-.04,.0,.042,.046],[-.082,.0,.034,.036]],[grey.darkened(.35),Color("1f1b19"),Color("1f1b19")])
		"badger_fl","badger_hl":
			f.finish=PELT
			limb(f,[[.01,.0,.034,.036],[-.050,.0,.029,.030],[-.073,-.018,.031,.018],[-.078,-.055,.022,.010]],[Color("191614")])
		"squirrel_body":
			smooth_tube(f,[[.105,.060,.004,.004],[.095,.062,.024,.028],[.060,.070,.037,.044],[.010,.084,.034,.042],[-.040,.084,.028,.034],[-.075,.089,.022,.026],[-.090,.094,.006,.008]],red,Color("ded3c1"))
		"squirrel_head":
			smooth_tube(f,[[.022,.000,.008,.010],[.010,.004,.022,.024],[-.014,.004,.026,.026],[-.036,-.004,.017,.017],[-.052,-.009,.007,.007],[-.056,-.009,.002,.002]],red.lightened(.05),Color("ded3c1"))
			for s in [-1.,1.]:f.sweep([Vector3(s*.013,.022,.004),Vector3(s*.017,.040,.008),Vector3(s*.018,.062,.012)],[Vector2(.008,.004),Vector2(.006,.003),Vector2(.001,.001)],red.darkened(.25),2.,8)
			eyes(f,Vector3(.021,.009,-.020),.011)
		"squirrel_tail":
			# Curls up behind the back.
			f.sweep([Vector3(0,0,-.01),Vector3(0,.010,.040),Vector3(0,.055,.078),Vector3(0,.115,.082),Vector3(0,.165,.098),Vector3(0,.185,.125)],[Vector2(.010,.010),Vector2(.026,.022),Vector2(.036,.026),Vector2(.036,.026),Vector2(.026,.020),Vector2(.003,.003)],red.darkened(.12),2.,12)
		"squirrel_fore":
			for s in [-1.,1.]:f.sweep([Vector3(s*.017,.012,.004),Vector3(s*.019,-.025,.0),Vector3(s*.019,-.058,-.004),Vector3(s*.019,-.062,-.020)],[Vector2(.010,.012),Vector2(.0075,.008),Vector2(.0055,.006),Vector2(.0045,.003)],red.darkened(.1),2.,8)
		"squirrel_hind":
			for s in [-1.,1.]:
				f.add("round",Vector3(s*.026,-.014,.0),Vector3(.034,.066,.066),red)
				f.sweep([Vector3(s*.029,-.044,.026),Vector3(s*.030,-.058,.008),Vector3(s*.030,-.060,-.030)],[Vector2(.007,.008),Vector2(.008,.006),Vector2(.0055,.0035)],red.darkened(.15),2.,8)
		"crow_body":
			f.finish=PLUME
			smooth_tube(f,[[.215,.215,.006,.006],[.170,.216,.034,.026],[.110,.210,.056,.052],[.040,.204,.070,.072],[-.030,.206,.072,.078],[-.090,.224,.058,.066],[-.130,.244,.044,.050],[-.150,.254,.030,.032]],ink,ink)
			fan(f,Vector3(0,.218,.14),.17,.055,ink.darkened(.1))
		"crow_head":
			f.finish=PLUME
			f.sweep([Vector3(0,-.030,.026),Vector3(0,.010,.004),Vector3(0,.038,-.010)],[Vector2(.044,.044),Vector2(.036,.038),Vector2(.034,.038)],ink,2.,14)
			f.add("round",Vector3(0,.050,-.020),Vector3(.066,.064,.080),ink)
			f.sweep([Vector3(0,.046,-.050),Vector3(0,.044,-.080),Vector3(0,.034,-.112)],[Vector2(.013,.015),Vector2(.010,.012),Vector2(.002,.002)],Color("0f0f11"),2.,8)
			eyes(f,Vector3(.029,.056,-.036),.009)
		"duck_body","hen_body":
			f.finish=PLUME
			var drake:=key=="duck_body"
			smooth_tube(f,[[.245,.232,.006,.005],[.205,.222,.040,.024],[.130,.200,.078,.058],[.040,.190,.096,.074],[-.050,.190,.098,.078],[-.120,.204,.078,.070],[-.160,.226,.050,.050],[-.172,.236,.020,.022]],Color("a7a39a") if drake else Color("7d6145"),Color("cfcabf") if drake else Color("a08463"))
			if drake:
				f.add("round",Vector3(0,.207,-.115),Vector3(.158,.125,.120),Color("4e2b1c"))
				f.add("round",Vector3(0,.214,.200),Vector3(.080,.050,.090),Color("17191a"))
			fan(f,Vector3(0,.226,.19),.09,.040,Color("d9d5cb") if drake else Color("6a5139"))
		"duck_head","hen_head":
			f.finish=PLUME
			var drake:=key=="duck_head"
			var hood:=Color("1c4a35") if drake else Color("7a5f42")
			f.sweep([Vector3(0,-.030,.020),Vector3(0,.012,.0)],[Vector2(.044,.046),Vector2(.031,.033)],Color("4e2b1c") if drake else hood,2.,14)
			if drake:f.sweep([Vector3(0,.012,.0),Vector3(0,.022,-.002)],[Vector2(.032,.034),Vector2(.031,.033)],Color("ece9e0"),2.,14)
			f.sweep([Vector3(0,.022,-.002),Vector3(0,.070,-.012)],[Vector2(.030,.032),Vector2(.031,.036)],hood,2.,14)
			f.add("round",Vector3(0,.088,-.022),Vector3(.064,.062,.086),hood)
			f.finish=BARE
			f.sweep([Vector3(0,.080,-.056),Vector3(0,.070,-.088),Vector3(0,.066,-.118)],[Vector2(.015,.014),Vector2(.017,.007),Vector2(.013,.004)],Color("c2a13a") if drake else Color("a06a34"),2.,10)
			eyes(f,Vector3(.028,.096,-.036),.010)
		"owl_body":
			f.finish=PLUME
			smooth_tube(f,[[.150,.215,.010,.008],[.120,.214,.045,.030],[.060,.210,.066,.054],[-.010,.208,.076,.070],[-.080,.220,.072,.070],[-.130,.240,.055,.056],[-.150,.250,.040,.042]],Color("c09a62"),Color("efe9dc"))
			fan(f,Vector3(0,.215,.11),.11,.050,Color("cbae7c"))
		"owl_head":
			f.finish=PLUME
			f.add("round",Vector3(0,.030,-.014),Vector3(.118,.112,.104),Color("bd9a68"))
			# The pale heart-shaped face.
			for s in [-1.,1.]:f.add("round",Vector3(s*.022,.032,-.046),Vector3(.062,.082,.040),Color("f1ece1"))
			eyes(f,Vector3(.024,.036,-.064),.014,Color("0a0808"))
			f.sweep([Vector3(0,.030,-.064),Vector3(0,.014,-.076),Vector3(0,.002,-.072)],[Vector2(.006,.006),Vector2(.005,.005),Vector2(.001,.001)],Color("cdb79a"),2.,6)
		"p_wing_l","p_wing_r":wing(f,-1. if key.ends_with("l") else 1.,Color("8f6038"),Color("6d5236"))
		"crow_wing_l","crow_wing_r":wing(f,-1. if key.ends_with("l") else 1.,ink,ink.darkened(.15))
		"duck_wing_l","duck_wing_r":wing(f,-1. if key.ends_with("l") else 1.,Color("8b857a"),Color("5c5850"))
		"hen_wing_l","hen_wing_r":wing(f,-1. if key.ends_with("l") else 1.,Color("7d6145"),Color("57432f"))
		"owl_wing_l","owl_wing_r":wing(f,-1. if key.ends_with("l") else 1.,Color("c8a56e"),Color("e3d3b2"))
		"crow_leg","duck_leg","hen_leg","owl_leg":
			var shank:=Color("16161a") if key=="crow_leg" else Color("b9b0a0") if key=="owl_leg" else Color("c0692c")
			f.finish=PLUME
			f.add("round",Vector3(0,-.012,0),Vector3(.034,.060,.042),ink if key=="crow_leg" else Color("d8cfbd") if key=="owl_leg" else Color("7d6f5c"))
			f.finish=BARE
			f.sweep([Vector3(0,-.035,.004),Vector3(0,-.085,.010),Vector3(0,-.142,.000)],[Vector2(.0062,.0062),Vector2(.0050,.0050),Vector2(.0055,.0055)],shank,2.,8)
			for j in 4:
				var toe:=Vector3([-.022,0.,.022,0.][j],-.146,[-.040,-.052,-.040,.022][j])
				f.sweep([Vector3(0,-.140,0),toe*Vector3(.6,1,.6)+Vector3(0,.003,0),toe],[Vector2(.0045,.0045),Vector2(.0055 if key[0] in ["d","h"] else .0035,.0035),Vector2(.0012,.0012)],shank,2.,6)

# One moving part: what to draw, where it is hinged, and how it is turned now.
class Part:
	var key:String
	var at:Vector3
	var turn:=Basis.IDENTITY
	var up:Part
	var size:=Vector3.ONE
	var full:Transform3D
	var batches:=[null,null,null]
	func pose(root:Transform3D)->void:full=(up.full if up else root)*Transform3D(turn,at)

# Leg lengths, hinges (across, height, front, rear), head, tail and body scale.
const FRAMES={
	Herd.FOX:["fox",.155,.162,.046,.317,-.17,.20,Vector3(0,.430,-.375),Vector3(0,.350,.28),1.],
	Herd.BOAR:["boar",.215,.212,.095,.427,-.30,.38,Vector3(0,.560,-.51),Vector3(0,.66,.56),1.],
	Herd.BADGER:["badger",.076,.078,.075,.154,-.19,.22,Vector3(0,.212,-.33),Vector3(0,.215,.34),1.05]}
const FEATHERS={Herd.PHEASANT:["p","p",1.,1.],Herd.CROW:["crow","crow",1.5,1.02],Herd.DUCK:["duck","hen",1.42,1.02],Herd.OWL:["owl","owl",1.6,1.05]}
var land
var pools
var kind:=0
var parts:Dictionary={}
var order:Array[Part]=[]
var size:=1.
var shown:=-1
var elapsed:=0.
var age:=0.
var gait:=0.
var owed:=0.
var lean:=0.
var drop:=0.
var bob:=Transform3D.IDENTITY
var furred:=true

func part(id:String,key:String,at:Vector3,up:Part=null)->Part:
	var p:=Part.new()
	p.key=key;p.at=at;p.up=up
	parts[id]=p;order.append(p)
	pools.want(key)
	return p

func place(valley,b)->void:
	land=valley;age=b.id*1.7;kind=b.kind
	pools=get_parent().pools
	size=1.+.06*sin(b.id*2.1)
	if kind==Herd.RABBIT or kind==Herd.SQUIRREL:
		var hare:=kind==Herd.RABBIT
		size*=1.12 if !b.leader else [1.05,.82][b.id%2]
		var n:="r" if hare else "squirrel"
		part("body",n+"_body",Vector3.ZERO)
		part("head",n+"_head",Vector3(0,.158,-.118) if hare else Vector3(0,.100,-.088))
		part("fore",n+"_fore",Vector3(0,.104,-.088) if hare else Vector3(0,.064,-.056))
		part("hind",n+"_hind",Vector3(0,.104,.078) if hare else Vector3(0,.064,.052))
		if !hare:part("tail","squirrel_tail",Vector3(0,.070,.092))
	elif FRAMES.has(kind):
		var r:Array=FRAMES[kind]
		size*=r[9]
		# Boar families have half-grown young.
		if kind==Herd.BOAR and b.leader:size*=[.92,.55,.50][b.id%3]
		part("body",r[0]+"_body",Vector3.ZERO)
		part("head",r[0]+"_head",r[7]);part("tail",r[0]+"_tail",r[8])
		for i in 4:
			var front:=i<2
			var top:=part("u"+str(i),r[0]+("_fu" if front else "_hu"),Vector3(r[3]*(-1. if i%2==0 else 1.),r[4],r[5] if front else r[6]))
			part("l"+str(i),r[0]+("_fl" if front else "_hl"),Vector3(0,-r[1],0),top)
	else:
		furred=false
		var r:Array=FEATHERS[kind]
		var n:String=r[b.id%2]
		size*=r[3]
		part("body",n+"_body",Vector3.ZERO)
		part("head",n+"_head",Vector3(0,.262,-.142))
		part("leg0",n+"_leg",Vector3(-.036,.148,0));part("leg1",n+"_leg",Vector3(.036,.148,0))
		part("wing0",n+"_wing_l",Vector3(-.052,.248,-.075));part("wing1",n+"_wing_r",Vector3(.052,.248,-.075))
	position=b.pos;rotation.y=b.yaw

func batch_of(p:Part,detail:int):
	if p.batches[detail]==null:p.batches[detail]=pools.batch(p.key,detail)
	return p.batches[detail]

# `away` is the distance through the lens, `ahead` whether it can be in view.
func tick(dt:float,b,eye:Vector3,_wet:int,away:=0.,ahead:=true)->void:
	var target:Vector3=b.pos+Vector3.UP*b.lift
	if shown!=b.state:shown=b.state;elapsed=0.
	age+=dt;elapsed+=dt;owed+=dt
	if !ahead or !visible or away>150. or shown==Herd.AWAY or eye.distance_squared_to(target)>FARTHEST*FARTHEST:
		position=target;rotation.y=b.yaw
		return
	if away<40. or Engine.get_process_frames()%(2 if away<80. else 3)==b.id%(2 if away<80. else 3):
		var step:=minf(owed,.1)
		owed=0.
		var blend:=1.-exp(-step*(28. if b.near or b.pace<.01 else 14.))
		position=target if position.distance_squared_to(target)>16. else position.lerp(target,blend)
		rotation.y=lerp_angle(rotation.y,b.yaw,blend)
		bob=Transform3D.IDENTITY
		if furred:
			if FRAMES.has(kind):trot(step,b)
			else:hop(step,b)
			var up:=0.
			if shown==Herd.CLIMB and b.lift>.02:up=PI*.5 if b.timer>0. or !get_parent().lead else -PI*.5
			elif away<60.:
				var way:=Vector3(sin(b.yaw),0,cos(b.yaw))*.25
				up=atan2(land.floor_at(b.pos.x+way.x,b.pos.z+way.z)-land.floor_at(b.pos.x-way.x,b.pos.z-way.z),.5)
			lean=lerpf(lean,up,1.-exp(-step*9.))
		else:
			lean=0.
			strut(step,b)
		var root:=Transform3D(Basis(Vector3.UP,rotation.y+PI)*Basis(Vector3.RIGHT,lean),position)*bob
		root.basis=root.basis.scaled_local(Vector3.ONE*size)
		for p in order:
			p.pose(root)
			if p.size!=Vector3.ONE:p.full.basis=p.full.basis.scaled_local(p.size)
	var detail:=2 if away>24. else 0 if furred and eye.distance_squared_to(position)<81. else 1
	for p in order:batch_of(p,detail).put(p.full)

static func roll(x:float)->Basis:return Basis(Vector3.RIGHT,x)

func hop(dt:float,b)->void:
	var hare:=kind==Herd.RABBIT
	var body:Part=parts.body
	var head:Part=parts.head
	var fore:Part=parts.fore
	var hind:Part=parts.hind
	var speed:float=b.pace
	var k:=1. if hare else .62
	gait+=dt*(2.2+speed*1.05)*TAU*.5*float(speed>.15)*(1. if hare else 1.5)
	if speed<=.15:gait=lerpf(gait,roundf(gait/TAU)*TAU,1.-exp(-dt*12.))
	var strength:=clampf(speed*.45,0.,1.)
	bob=Transform3D(roll(-.30*cos(gait)*strength),Vector3(0,maxf(0.,sin(gait))*strength*(.055+.022*speed)*k,0))
	hind.turn=roll((1.05*maxf(0.,sin(gait+.9))-.55*maxf(0.,-sin(gait+.9)))*strength)
	fore.turn=roll((-1.1*maxf(0.,sin(gait+.3))+.5*maxf(0.,-sin(gait)))*strength)
	# Sits up when wary, noses the grass when calm. Resting it sinks flat.
	var up:=1. if shown==Herd.ALERT or shown==Herd.IDLE and fmod(age*.13,1.)<.3 else 0.
	var feed:=1. if shown==Herd.GRAZE or shown==Herd.DRINK else 0.
	var ease_in:=1.-exp(-dt*9.)
	lean_body=lerpf(lean_body,up,ease_in)
	dip=lerpf(dip,feed,ease_in)
	drop=lerpf(drop,.030*float(shown==Herd.REST),ease_in)
	body.turn=roll(.50*lean_body);body.at.y=.028*lean_body*k
	bob.origin.y-=drop*k
	var home:=Vector3(0,.158,-.118) if hare else Vector3(0,.100,-.088)
	head.at=home+(Vector3(0,.075,.040)*lean_body+Vector3(0,-.062,-.024)*dip)*k
	head.turn=Basis(Vector3.UP,.30*sin(age*.9)*(1.-dip)*(1.-strength))*roll(.12*lean_body-.62*dip+.05*sin(age*9.)*dip)
	fore.at=(Vector3(0,.104,-.088) if hare else Vector3(0,.064,-.056))+Vector3(0,.062,.020)*lean_body*k
	if !hare:
		parts.tail.at=Vector3(0,.070-.02*lean_body,.092)
		parts.tail.turn=roll(-.95*strength+.12*sin(age*2.1)+.5*float(shown==Herd.CLIMB)*pow(maxf(0.,sin(age*3.)),6.))
var lean_body:=0.
var dip:=0.

# Fox, boar and badger. Feet cycle at the pace the body really moves.
func trot(dt:float,b)->void:
	var r:Array=FRAMES[kind]
	var speed:float=b.pace/size
	var length:float=r[1]+r[2]
	var fast:=smoothstep(1.6,3.2,speed)
	var swing:=clampf(speed*.9,0.,1.)*lerpf(.44,.78,fast)
	if speed>.05:gait=fposmod(gait+dt*TAU*speed/(4.*length*sin(maxf(.2,swing))*lerpf(1.,1.9,fast)),TAU)
	var lying:=shown==Herd.REST
	drop=lerpf(drop,float(lying),1.-exp(-dt*3.))
	dip=lerpf(dip,float(shown==Herd.GRAZE or shown==Herd.DRINK),1.-exp(-dt*4.))
	for i in 4:
		var front:=i<2
		# Walk: each foot in turn. Run: front pair, then hind pair.
		var phase:float=gait+TAU*lerpf([.25,.75,.0,.5][i],[.0,.10,.52,.62][i],fast)
		var a:=sin(phase)*swing
		# The knee folds only while the foot is off the ground.
		var fold:=maxf(0.,cos(phase))*swing*(1.25 if front else 1.05)
		var stand:=.0 if front else .12
		parts["u"+str(i)].turn=roll(lerpf(a+stand+(0. if front else fold*.35),1.25 if front else 1.15,drop))
		parts["l"+str(i)].turn=roll(lerpf(-fold-stand*(1. if front else 1.9),-2.45 if front else -2.3,drop))
	var rise:float=absf(sin(gait+.4))*lerpf(.012,.16*length,fast)*clampf(speed,0.,1.)-drop*(r[4]*.66)
	bob=Transform3D(roll(.10*sin(gait)*fast),Vector3(0,rise,0))
	var head:Part=parts.head
	var tall:=float(shown==Herd.ALERT)
	lean_body=lerpf(lean_body,tall,1.-exp(-dt*7.))
	var reach:Vector3={Herd.FOX:Vector3(0,-.215,-.035),Herd.BOAR:Vector3(0,-.10,-.06),Herd.BADGER:Vector3(0,-.055,-.03)}[kind]
	head.at=r[7]+reach*dip+Vector3(0,.018,0)*lean_body*float(kind!=Herd.BOAR)+Vector3(0,-.012*sin(gait*2.)*swing-.06*drop*float(kind==Herd.FOX),0)
	head.turn=Basis(Vector3.UP,.42*sin(age*.8)*(1.-dip)*(1.-clampf(speed,0.,1.))*(1.-lean_body))*roll(-(.62 if kind==Herd.FOX else .38)*dip+.16*lean_body+.045*sin(age*5.)*dip-.12*fast*float(kind==Herd.FOX))
	parts.tail.turn=Basis(Vector3.UP,.18*sin(age*1.6)+.8*drop*float(kind==Herd.FOX))*roll((.42 if kind==Herd.FOX else .9)*fast+.06*sin(gait*2.))

func strut(dt:float,b)->void:
	var head:Part=parts.head
	var flying:=shown==Herd.FLY
	var swims:=shown==Herd.SWIM
	# The whole body tips to reach the ground, so the neck stays joined.
	var feed:=float(shown==Herd.GRAZE)
	var peck:=feed*(.72+.28*sin(age*5.2)*float(sin(age*.7)>0.))
	# Ducks on the water dabble now and then.
	if swims and b.pace<.05:peck=smoothstep(.72,.95,sin(age*.6+b.id))*.75
	var rising:bool=flying and elapsed<1.4
	dip=lerpf(dip,peck,1.-exp(-dt*7.))
	lean_body=lerpf(lean_body,(.34 if rising else .05) if flying else -.62*dip,1.-exp(-dt*7.))
	drop=lerpf(drop,.155 if swims else .10*float(shown==Herd.REST),1.-exp(-dt*6.))
	bob=Transform3D(roll(lean_body),Vector3(0,-drop+(.008*sin(age*1.9+b.id) if swims else 0.),0))
	gait+=dt*b.pace*(9. if b.pace<1.5 else 6.)
	var swing:=sin(gait)*clampf(b.pace*.9,0.,.75)
	parts.leg0.turn=roll(-1.3 if flying else swing);parts.leg1.turn=roll(-1.3 if flying else -swing)
	var nod:=.018*sin(gait*2.)*clampf(b.pace,0.,1.)*float(!swims)
	stretch=lerpf(stretch,float(flying),1.-exp(-dt*9.))
	var long_neck:=float(kind==Herd.DUCK)
	head.at=Vector3(0,.262-.022*dip-.050*stretch*long_neck,-.142-.010*dip+nod-(.02+.035*long_neck)*stretch)
	head.turn=Basis(Vector3.UP,.5*sin(age*1.3)*(1.-feed)*(1.-stretch))*roll(-1.15*dip-(.42 if kind==Herd.DUCK else .3 if kind!=Herd.OWL else .1)*stretch)
	var wide:float=FEATHERS[kind][2]
	var rate:=58. if elapsed<1.8 else 34.
	var beat:=.95 if elapsed<1.8 else .30
	match kind:
		Herd.CROW:rate=23.;beat=.70 if elapsed<2. or sin(age*1.3+b.id)>-.3 else .10
		Herd.DUCK:rate=47.;beat=.62
		Herd.OWL:rate=15.;beat=.58 if sin(age*1.1+b.id)>-.1 else .06
	var flap:=sin(age*rate)*beat+.18
	for i in 2:
		var s:=-1. if i==0 else 1.
		var wing_part:Part=parts["wing"+str(i)]
		# Folded wings point back along the flank. Spread wings beat.
		var goal:=Basis(Vector3.BACK,s*flap) if flying else Basis(Vector3.BACK,-s*1.22)*Basis(Vector3.UP,-s*1.32)
		wing_part.turn=Basis(wing_part.turn.get_rotation_quaternion().slerp(goal.get_rotation_quaternion(),1.-exp(-dt*(60. if flying else 10.))))
		wing_part.size=Vector3(lerpf(1.,wide,stretch),1.,lerpf(.45,minf(wide,1.3),stretch))
var stretch:=0.
