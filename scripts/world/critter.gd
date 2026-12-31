extends Node3D
# Rabbits and pheasants, built once from skinned rings and posed by code.
const F=preload("res://scripts/world/forge.gd")
const Herd=preload("res://scripts/world/fauna.gd")
const FUR=1.
const PLUME=.8
const BARE=.5
static var made:Dictionary={}
static var pelt:ShaderMaterial
static var plush:ShaderMaterial
var land
var inner:=Node3D.new()
var parts:Dictionary={}
var shown:=-1
var elapsed:=0.
var age:=0.
var gait:=0.
var close:=false
var rabbit:=true

static func fleece()->ShaderMaterial:
	if !pelt:
		pelt=ShaderMaterial.new();pelt.shader=preload("res://shaders/pelt.gdshader")
		plush=pelt.duplicate()
		var last:=plush
		for j in 5:
			var layer:ShaderMaterial=pelt.duplicate()
			layer.set_shader_parameter("shell",(j+1.)/5.)
			last.next_pass=layer;last=layer
	return pelt

static func tube(f:F,rows:Array,tones:Array)->void:
	# Rows are [z, y, half width, half height]; tones follow the same length.
	for i in rows.size()-1:
		var ring:=[]
		for j in 2:
			var row:Array=rows[i+j]
			ring.append(F.superellipse(Vector3(0,row[1],row[0]),Vector2(row[2],row[3]),2.,18))
		f.hull(ring,tones[mini(i,tones.size()-1)],false)

static func smooth_tube(f:F,rows:Array,tone:Color,under:Color)->void:
	var rings:=[]
	for i in rows.size():
		var row:Array=rows[i]
		rings.append(F.superellipse(Vector3(0,row[1],row[0]),Vector2(row[2],row[3]),2.05,20))
	var from:=f.positions.size()
	f.hull(rings,tone,false)
	for i in range(from,f.positions.size()):
		var pale:=smoothstep(.25,.8,-f.normals[i].y)
		f.colors[i]=Color(tone.lerp(under,pale),f.finish)

static func mesh(key:String)->Mesh:
	if made.has(key):return made[key]
	var f:=F.new()
	f.finish=FUR
	var coat:=Color("86725a")
	var pale:=Color("cfc3ad")
	var copper:=Color("9a4a22")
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
		_:
			# Wing, spread along +X from the shoulder.
			f.finish=PLUME
			var mirror:=-1. if key.ends_with("l") else 1.
			f.sweep([Vector3(0,0,.0)*mirror,Vector3(mirror*.08,.012,-.006),Vector3(mirror*.17,.012,.004),Vector3(mirror*.24,.004,.020),Vector3(mirror*.285,-.004,.040)],[Vector2(.056,.010),Vector2(.066,.009),Vector2(.060,.006),Vector2(.042,.004),Vector2(.010,.002)],Color("8f6038"),2.,14,Vector3.BACK)
			for i in 9:
				var t:=i/8.
				var root:=Vector3(mirror*lerpf(.05,.25,t),.004,.03)
				var out:=Vector3(mirror*lerpf(.02,.085,t),-.006,lerpf(.075,.030,t))
				f.sweep([root,root+out*.6,root+out],[Vector2(.013,.002),Vector2(.0125,.0016),Vector2(.004,.001)],Color("6d5236").darkened(.12*(i%2)),2.,6)
	made[key]=f.bake(fleece())
	return made[key]

func part(key:String,at:Vector3)->MeshInstance3D:
	var obj:=F.instance(inner,mesh(key),at)
	obj.gi_mode=GeometryInstance3D.GI_MODE_DYNAMIC
	obj.visibility_range_end=150.
	parts[key if !parts.has(key) else key+"2"]=obj
	return obj

func place(valley,b)->void:
	land=valley;age=b.id*1.7
	rabbit=b.kind==Herd.RABBIT
	add_child(inner);inner.rotation.y=PI
	inner.scale=Vector3.ONE*(1.12+.05*sin(b.id*2.1))
	if rabbit:
		part("r_body",Vector3.ZERO);part("r_head",Vector3(0,.158,-.118))
		part("r_fore",Vector3(0,.104,-.088));part("r_hind",Vector3(0,.104,.078))
	else:
		part("p_body",Vector3.ZERO);part("p_head",Vector3(0,.262,-.142))
		part("p_leg",Vector3(-.036,.148,.000));part("p_leg",Vector3(.036,.148,.000))
		part("p_wing_l",Vector3(-.052,.248,-.075));part("p_wing_r",Vector3(.052,.248,-.075))
	position=b.pos;rotation.y=b.yaw

func tick(dt:float,b,eye:Vector3,_wet:int)->void:
	var target:Vector3=b.pos+Vector3.UP*b.lift
	var blend:=1.-exp(-dt*28.)
	position=target if position.distance_squared_to(target)>16. else position.lerp(target,blend)
	rotation.y=lerp_angle(rotation.y,b.yaw,blend)
	if shown!=b.state:shown=b.state;elapsed=0.
	age+=dt;elapsed+=dt
	var away:=eye.distance_to(position)
	if away>150.:return
	if rabbit:
		var near:=away<9.
		if near!=close:
			close=near
			for obj in parts.values():obj.material_override=plush if near else null
		hop(dt,b)
	else:strut(dt,b)

func hop(dt:float,b)->void:
	var body=parts.r_body
	var head=parts.r_head
	var fore=parts.r_fore
	var hind=parts.r_hind
	var speed:float=b.pace
	gait+=dt*(2.2+speed*1.05)*TAU*.5*float(speed>.15)
	if speed<=.15:gait=lerpf(gait,roundf(gait/TAU)*TAU,1.-exp(-dt*12.))
	var strength:=clampf(speed*.45,0.,1.)
	var leap:=maxf(0.,sin(gait))*strength
	inner.position.y=leap*(.055+.022*speed)
	inner.rotation.x=-.30*cos(gait)*strength
	hind.rotation.x=(1.05*maxf(0.,sin(gait+.9))-.55*maxf(0.,-sin(gait+.9)))*strength
	fore.rotation.x=(-1.1*maxf(0.,sin(gait+.3))+.5*maxf(0.,-sin(gait)))*strength
	# Sits up when wary, noses the grass when calm.
	var up:=1. if shown==Herd.ALERT else 0.
	var feed:=1. if shown==Herd.GRAZE else 0.
	var ease_in:=1.-exp(-dt*9.)
	body.rotation.x=lerpf(body.rotation.x,.50*up,ease_in)
	body.position.y=lerpf(body.position.y,.028*up,ease_in)
	var nose:Vector3=Vector3(0,.158,-.118)+Vector3(0,.075,.040)*up+Vector3(0,-.062,-.024)*feed
	head.position=head.position.lerp(nose,ease_in)
	head.rotation.x=lerpf(head.rotation.x,.12*up-.62*feed+.05*sin(age*9.)*feed,ease_in)
	head.rotation.y=.30*sin(age*.9)*(1.-feed)*(1.-strength)
	fore.position=fore.position.lerp(Vector3(0,.104+.062*up,-.088+.020*up),ease_in)

func strut(dt:float,b)->void:
	var head=parts.p_head
	var flying:bool=shown==Herd.FLY
	# The whole body tips to reach the ground, so the neck stays joined.
	var feed:=1. if shown==Herd.GRAZE else 0.
	var peck:=feed*(.72+.28*sin(age*5.2)*float(sin(age*.7)>0.))
	inner.rotation=Vector3(lerp_angle(inner.rotation.x,.34 if flying and b.timer>1. else -.62*peck,1.-exp(-dt*7.)),PI,0.)
	inner.position.y=0.
	gait+=dt*b.pace*(9. if b.pace<1.5 else 6.)
	var swing:=sin(gait)*clampf(b.pace*.9,0.,.75)
	parts.p_leg.rotation.x=swing if !flying else 1.25
	parts.p_leg2.rotation.x=-swing if !flying else 1.25
	var nod:=.018*sin(gait*2.)*clampf(b.pace,0.,1.)
	head.position=head.position.lerp(Vector3(0,.262-.022*peck,-.142-.010*peck+nod-.02*float(flying)),1.-exp(-dt*11.))
	head.rotation.x=lerpf(head.rotation.x,-1.15*peck-.7*float(flying),1.-exp(-dt*9.))
	head.rotation.y=.5*sin(age*1.3)*(1.-feed)*float(!flying)
	var flap:=sin(age*(58. if elapsed<1.8 else 34.))*(.95 if elapsed<1.8 else .30)+.18
	for s in [-1.,1.]:
		var wing=parts.p_wing_l if s<0. else parts.p_wing_r
		# Folded wings point back along the flank. Spread wings beat.
		var pose:=Basis(Vector3.BACK,s*flap) if flying else Basis(Vector3.BACK,-s*1.22)*Basis(Vector3.UP,-s*1.32)
		wing.quaternion=wing.quaternion.slerp(pose.get_rotation_quaternion(),1.-exp(-dt*(60. if flying else 10.)))
