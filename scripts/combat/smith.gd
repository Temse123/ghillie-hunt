extends RefCounted
# Three rifles drawn from real layouts. All share the scope axis at the origin,
# the bore 93 mm below it and the muzzle toward -Z.
const F=preload("res://scripts/world/forge.gd")
const BORE=-.093
const LENGTH=[1.32,1.29,1.61]
const OBJECTIVE=[.053,.057,.061]
const TUBE=[.0265,.0285,.0315]
const BLUED=Color("323b42")
const PHOSPHATE=Color("414644")
const BRIGHT=Color("909691")
const BLACK=Color("15181a")
const BRASS=Color("8d7446")
static var parts:Dictionary={}

static func screw(f:F,at:Vector3,side:float,r:float=.0062)->void:
	f.rod(at,at+Vector3.RIGHT*side*.003,r*2.,BRIGHT.darkened(.45))
	f.rod(at+Vector3.RIGHT*side*.003,at+Vector3.RIGHT*side*.0034,r*1.1,BLACK)

# Guard bow, curved blade and the pins that hold them.
static func trigger(f:F,top:float,color:Color)->void:
	f.finish=F.STEEL
	var bow:=[]
	for j in 15:
		var a:=PI*j/14.
		bow.append(Vector3(0,top-.062*pow(sin(a),.62),-.197+.060*cos(a)))
	f.sweep(bow,[Vector2(.0115,.0032)],color,4.,10)
	f.sweep([Vector3(0,top+.004,-.196),Vector3(0,top-.016,-.193),Vector3(0,top-.032,-.198),Vector3(0,top-.044,-.208)],[Vector2(.0058,.0052),Vector2(.0056,.0042),Vector2(.0056,.0036),Vector2(.0048,.0026)],BRIGHT.darkened(.25),2.6,10)

static func grip(f:F,color:Color,rake:float,half:float,panels:Color)->void:
	var line:=[]
	var size:=[]
	for i in 9:
		var t:=i/8.
		line.append(Vector3(0,-.148-.137*t,-.137+rake*t+.011*sin(t*PI)))
		# A slight palm swell and the flare at the heel.
		size.append(Vector2(half*(.93+.17*sin(t*PI)+.07*t*t),.036-.006*sin(t*PI)+.004*t))
	f.sweep(line,size,color,2.5,20)
	f.finish=F.RUBBER
	for s in [-1.,1.]:
		for i in 9:
			var t:=.20+i*.075
			for j in 3:
				f.add("ball",Vector3(s*half*(.90+.17*sin(t*PI)),-.148-.137*t,-.137+rake*t+.011*sin(t*PI)+(j-1)*.013+(i%2)*.006),Vector3(.010,.011,.0125),panels)

static func rail(f:F,from:float,to:float,y:float,color:Color)->void:
	f.finish=F.STEEL
	f.carve([[from,y,.0135,.0045],[to,y,.0135,.0045]],color,7.,16)
	if f.coarse:return
	var z:=from-.008
	while z>to+.006:
		f.carve([[z,y+.0068,.0160,.0040],[z-.0092,y+.0068,.0160,.0040]],color,6.,12)
		z-=.0165

static func dial(f:F,center:Vector3,axis:Vector3,r:float,h:float,color:Color,ticks:Color)->void:
	var side:=axis.cross(Vector3.BACK).normalized()
	var frame:=Basis(side,-axis.cross(side)*-1.,axis)
	frame=Basis(side,Vector3.BACK*signf(side.cross(Vector3.BACK).dot(axis)),axis)
	var rings:=[]
	for row in [[0.,r*1.16],[.007,r*1.16],[.0072,r*.94],[.0135,r*.94],[.0138,r],[h-.004,r],[h,r*.90]]:
		var ring:=PackedVector3Array()
		var knurl:bool=row[0]>.0136 and row[0]<h-.001
		for j in 48:
			var a:=-TAU*j/48.
			var rr:float=row[1]*(1.-(.050 if knurl and j%2 else 0.))
			ring.append(center+frame*Vector3(cos(a)*rr,sin(a)*rr,row[0]))
		rings.append(ring)
	f.hull(rings,color)
	for j in 20:
		var a:=TAU*j/20.
		var out:=frame*Vector3(cos(a),sin(a),0)
		var tall:=.0056 if j%5==0 else .0036
		f.rod(center+out*r*.945+axis*.0076,center+out*r*.945+axis*(.0076+tall),.0013,ticks)

static func scope(f:F,style:int,r:float)->void:
	f.finish=F.ANODIZED
	var t:float=TUBE[style]
	var o:float=OBJECTIVE[style]
	var skin:Color=[Color("24292c"),Color("24292e"),Color("373932")][style]
	# Rubber brow, ocular bell, magnification ring, tube, objective bell.
	f.lathe([Vector2(.040,r*.985),Vector2(.033,r*1.005),Vector2(-.018,r*1.0),Vector2(-.024,r*.93),Vector2(-.030,r*.93),Vector2(-.034,r*.97),Vector2(-.058,r*.95),Vector2(-.092,lerpf(r,t,.62)),Vector2(-.112,t*1.16),Vector2(-.116,t*1.32),Vector2(-.138,t*1.32),Vector2(-.142,t),
		Vector2(-.40,t),Vector2(-.418,t*1.03),Vector2(-.462,lerpf(t,o,.42)),Vector2(-.502,lerpf(t,o,.86)),Vector2(-.522,o*.97),Vector2(-.606,o*.985),Vector2(-.610,o),Vector2(-.640,o)],Vector2.ZERO,skin,40)
	for j in 24:
		var a:=TAU*j/24.
		f.add("box",Vector3(cos(a),sin(a),0)*t*1.325+Vector3(0,0,-.127),Vector3(.0042,.0032,.019),skin.lightened(.05),Basis(Vector3.BACK,a))
	f.rod(Vector3(0,t*1.3,-.127),Vector3(0,t*1.85,-.127),.010,skin)
	# Machined edges, recessed index line and focus scale on the ocular.
	f.finish=F.STEEL
	for z in [.031,-.018,-.058,-.612]:
		var radius:float=o if z<-.6 else r*(.962 if z<-.05 else 1.008)
		f.lathe([Vector2(z+.0017,radius),Vector2(z+.0007,radius+.0008),Vector2(z-.0017,radius)],Vector2.ZERO,PHOSPHATE,40)
	var accent:Color=[Color("b69048"),Color("708081"),Color("9d8c67")][style]
	f.lathe([Vector2(-.024,r*.954),Vector2(-.029,r*.954)],Vector2.ZERO,accent,40)
	if !f.coarse:
		for i in 17:
			var a:=PI*(.25+i/24.)
			var n:=Vector3(cos(a),sin(a),0)
			var length:=.011 if i%4==0 else .005
			f.add("box",n*r*1.005+Vector3.BACK*(.009-length*.5),Vector3(.0013,.0012,length),Color("b8bdaf"),Basis(Vector3.BACK,a))
		for i in 48:
			var a:=TAU*i/48.
			var n:=Vector3(cos(a),sin(a),0.)
			f.add("box",n*r*.974+Vector3.FORWARD*.045,Vector3(.0027,.0024,.020),skin,Basis(Vector3.BACK,a))
	f.finish=F.ANODIZED
	# Turret saddle and three dials.
	var tall:float=[.032,.040,.049][style]
	f.lathe([Vector2(-.238,t*1.02),Vector2(-.246,t*1.18),Vector2(-.324,t*1.18),Vector2(-.332,t*1.02)],Vector2.ZERO,skin,32)
	var mark:=Color("d0d2c8")
	dial(f,Vector3(0,t*1.05,-.285),Vector3.UP,[.020,.0235,.027][style],tall,skin,mark)
	dial(f,Vector3(t*1.05,0,-.285),Vector3.RIGHT,[.019,.021,.023][style],tall*.8,skin,mark)
	if style:dial(f,Vector3(-t*1.05,0,-.285),Vector3.LEFT,.022,.027,skin,mark)
	# Split rings, clamped to the base with cross bolts.
	for z in [-.198,-.383]:
		f.lathe([Vector2(z+.0165,t*1.07),Vector2(z+.0145,t*1.19),Vector2(z-.0145,t*1.19),Vector2(z-.0165,t*1.07)],Vector2.ZERO,PHOSPHATE,28)
		f.carve([[z+.0145,-t-.012,.0185,.0165],[z-.0145,-t-.012,.0185,.0165]],PHOSPHATE,5.,16)
		for s in [-1.,1.]:
			f.add("box",Vector3(s*(t*1.22),0,z),Vector3(.010,.014,.028),PHOSPHATE)
			for off in [-.0085,.0085]:f.rod(Vector3(s*t*1.23,.006,z+off),Vector3(s*t*1.23,.010,z+off),.0068,BRIGHT.darkened(.35))
			screw(f,Vector3(s*.0185,-t-.017,z),s,.0056)
	f.finish=F.LENS
	f.add("round",Vector3(0,0,.054),Vector3(r*1.52,r*1.52,.011),Color(r*10.,.25,.28))
	f.add("round",Vector3(0,0,-.637),Vector3(o*1.80,o*1.80,.012),Color(o*.9/.101,.12,.11))
	f.finish=F.RUBBER
	f.lathe([Vector2(.036,r*1.035),Vector2(.046,r*1.03),Vector2(.0535,r*.985),Vector2(.0545,r*.92),Vector2(.052,r*.84),Vector2(.036,r*.80)],Vector2.ZERO,BLACK,40)

static func action(f:F,color:Color,r:float,rear:float,front:float)->void:
	f.finish=F.STEEL
	var at:=Vector2(0,BORE)
	f.lathe([Vector2(rear+.012,r*.62),Vector2(rear,r*.88),Vector2(rear-.03,r),Vector2(-.150,r)],at,color,32)
	f.lathe([Vector2(-.292,r),Vector2(front+.004,r),Vector2(front,r*.96)],at,color,32)
	# Open ejection port between the bridge and the ring, with its lower wall.
	var rings:=[]
	for z in [-.150,-.292]:
		var ring:=PackedVector3Array()
		for j in 15:
			var a:=lerpf(deg_to_rad(82.),deg_to_rad(338.),j/14.)
			ring.append(Vector3(cos(a)*r,BORE+sin(a)*r,z))
		for j in 15:
			var a:=lerpf(deg_to_rad(338.),deg_to_rad(82.),j/14.)
			ring.append(Vector3(cos(a)*r*.80,BORE+sin(a)*r*.80,z))
		rings.append(ring)
	f.hull(rings,color,false)
	f.lathe([Vector2(-.291,r*.79),Vector2(-.293,r*.79)],at,BLACK,20)

static func barrel(f:F,rows:Array,color:Color,flutes:int=0,cut:float=0.,from:float=0.,to:float=0.)->void:
	f.finish=F.STEEL
	f.lathe(rows,Vector2(0,BORE),color,flutes*6 if flutes else 28,flutes,cut,from,to)

static func bore(f:F,tip:float,r:float)->void:
	f.finish=F.RUBBER
	f.lathe([Vector2(tip+.0005,r),Vector2(tip-.0006,r)],Vector2(0,BORE),Color("040505"),20)

static func brake(f:F,from:float,to:float,r:float,ports:int,color:Color)->void:
	f.finish=F.STEEL
	f.lathe([Vector2(from+.010,r*.80),Vector2(from,r),Vector2(to+.004,r),Vector2(to,r*.90)],Vector2(0,BORE),color,32)
	var pitch:=(from-to)/(ports+.6)
	for i in ports:
		var z:=from-pitch*(i+.72)
		for s in [-1.,1.]:
			f.finish=F.RUBBER
			f.add("box",Vector3(s*r*.76,BORE,z),Vector3(r*.56,r*1.02,pitch*.50),Color("060707"),Basis(Vector3.UP,-s*.30))
			f.finish=F.STEEL
			f.add("box",Vector3(s*r*.99,BORE,z+pitch*.33),Vector3(.004,r*1.1,pitch*.11),color.lightened(.12))
	bore(f,to,r*.42)

static func swivel(f:F,at:Vector3)->void:
	f.finish=F.STEEL
	f.rod(at,at+Vector3.DOWN*.012,.010,BLUED)
	var loop:=[]
	for j in 13:
		var a:=TAU*j/12.
		loop.append(at+Vector3(cos(a)*.019,-.026+sin(a)*.013,0))
	f.sweep(loop,[Vector2(.0024,.0024)],BLUED,2.,6,Vector3.BACK)

static func alder(f:F)->void:
	var wood:=Color("89512e")
	f.finish=F.WALNUT
	# One-piece sporter stock: cheek comb, slim wrist, schnabel fore-end.
	f.carve([[.352,-.188,.0275,.081],[.300,-.182,.0285,.076],[.215,-.174,.0285,.067],[.130,-.167,.0270,.057],[.075,-.163,.0240,.047],[.020,-.160,.0225,.040],[-.040,-.157,.0240,.039],[-.085,-.153,.0275,.043],[-.140,-.147,.0315,.041],[-.215,-.145,.0335,.041],[-.300,-.147,.0345,.041],[-.400,-.146,.0340,.041],[-.520,-.142,.0320,.040],[-.640,-.137,.0295,.036],[-.705,-.133,.0265,.032],[-.728,-.134,.0275,.034],[-.742,-.133,.0225,.029]],wood,2.5,30)
	# Raised cheek rest on the left, blended with a shadow line.
	f.add("round",Vector3(-.021,-.140,.180),Vector3(.034,.060,.215),wood)
	grip(f,wood,.052,.0245,wood.darkened(.34))
	f.finish=F.RUBBER
	f.carve([[.352,-.188,.0282,.082],[.356,-.188,.0282,.082]],Color("d8d2c0"),2.5,30)
	f.carve([[.356,-.188,.0282,.082],[.374,-.188,.0282,.082],[.379,-.188,.0250,.078]],Color("3b2620"),2.5,30)
	# Hand-cut checkering on both sides of the fore-end.
	f.finish=F.WALNUT
	for s in [-1.,1.]:
		for i in 20:
			for j in 6:
				var y:=-.158+j*.0082
				var z:=-.402-i*.0106-(j%2)*.0053
				var half:=.0338-.0030*clampf((-z-.42)/.2,0.,1.)
				var x:=half*pow(maxf(.02,1.-pow(absf((y+.144)/.041),2.5)),.4)
				f.add("box",Vector3(s*x,y,z),Vector3(.0030,.0062,.0062),wood.darkened(.38),Basis(Vector3.RIGHT,PI*.25))
	action(f,BLUED,.0285,-.036,-.342)
	f.finish=F.STEEL
	f.carve([[-.170,-.062,.012,.0065],[-.226,-.062,.012,.0065]],BLUED,5.,14)
	f.carve([[-.355,-.062,.012,.0065],[-.411,-.062,.012,.0065]],BLUED,5.,14)
	# Floorplate, latch and action screws let into the wood.
	f.carve([[-.132,-.187,.0165,.0042],[-.385,-.187,.0165,.0042]],BLUED,5.,14)
	trigger(f,-.181,BLUED)
	barrel(f,[Vector2(-.334,.0275),Vector2(-.375,.0275),Vector2(-.455,.0215),Vector2(-.62,.0190),Vector2(-.95,.0168),Vector2(-1.300,.0152),Vector2(-1.302,.0166),Vector2(-1.314,.0166),Vector2(-1.32,.0130)],BLUED)
	# Banded front sight on its ramp.
	f.carve([[-1.215,BORE+.013,.0055,.0010],[-1.245,BORE+.019,.0055,.0052],[-1.285,BORE+.021,.0055,.0070]],BLUED,4.,12)
	f.finish=F.RUBBER
	f.add("ball",Vector3(0,BORE+.031,-1.282),Vector3(.0065,.0065,.004),Color("e8e3cf"))
	bore(f,-1.32,.0072)
	swivel(f,Vector3(0,-.177,-.655));swivel(f,Vector3(0,-.246,.235))

static func merlin(f:F)->void:
	var shell:=Color("4b4f3e")
	action(f,PHOSPHATE,.030,-.030,-.345)
	rail(f,-.040,-.735,-.0615,BLACK)
	# Machined chassis with a flared magazine well.
	f.finish=F.ANODIZED
	f.carve([[-.010,-.140,.0230,.026],[-.030,-.140,.0290,.034],[-.215,-.140,.0300,.036],[-.224,-.152,.0350,.046],[-.368,-.152,.0350,.046],[-.378,-.137,.0330,.039],[-.392,-.133,.0330,.038]],shell,5.,28)
	f.carve([[-.219,-.196,.0385,.0085],[-.373,-.196,.0385,.0085]],shell.darkened(.12),5.,24)
	# Free-floated handguard: chamfered, slotted on seven faces.
	f.carve([[-.390,-.1225,.0365,.0565],[-.396,-.1225,.0385,.0585],[-.770,-.1185,.0370,.0525],[-.778,-.1185,.0345,.0500]],shell,3.6,32)
	for i in 6:
		var z:=-.442-i*.056
		for s in [-1.,1.]:
			f.finish=F.RUBBER
			for y in [-.100,-.134]:
				var rim:=PackedVector3Array()
				f.sweep([Vector3(s*.0372,y,z+.018),Vector3(s*.0374,y,z+.012),Vector3(s*.0374,y,z-.012),Vector3(s*.0372,y,z-.018)],[Vector2(.0020,.0025),Vector2(.0022,.0062),Vector2(.0022,.0062),Vector2(.0020,.0025)],Color("0a0c0b"),2.5,10)
	grip(f,BLACK.lightened(.06),.050,.0235,Color("2a2d2b"))
	trigger(f,-.176,BLACK)
	# Folding skeleton stock with cheek riser and adjustable pad.
	f.finish=F.STEEL
	f.carve([[.034,-.140,.0220,.030],[-.012,-.140,.0220,.030]],BLACK,4.,20)
	f.rod(Vector3(.026,-.166,.010),Vector3(.026,-.112,.010),.016,BRIGHT.darkened(.5))
	f.finish=F.POLYMER
	f.carve([[.300,-.128,.0165,.0190],[.030,-.136,.0165,.0230]],shell,4.5,20)
	f.sweep([Vector3(0,-.250,.315),Vector3(0,-.224,.230),Vector3(0,-.180,.110),Vector3(0,-.158,.040)],[Vector2(.0140,.0150),Vector2(.0135,.0125),Vector2(.0135,.0125),Vector2(.0140,.0170)],shell,4.,16)
	f.carve([[.312,-.187,.0190,.084],[.292,-.187,.0190,.082]],shell,4.5,24)
	f.carve([[.268,-.094,.0195,.0120],[.258,-.092,.0225,.0155],[.105,-.092,.0225,.0155],[.092,-.096,.0185,.0110]],BLACK.lightened(.05),2.8,24)
	f.finish=F.STEEL
	for z in [.140,.225]:f.rod(Vector3(0,-.120,z),Vector3(0,-.098,z),.011,BRIGHT.darkened(.3))
	for y in [-.150,-.222]:f.rod(Vector3(0,y,.300),Vector3(0,y,.342),.012,BRIGHT.darkened(.3))
	for s in [-1.,1.]:
		f.rod(Vector3(s*.0225,-.116,.182),Vector3(s*.0275,-.116,.182),.019,BLACK)
		screw(f,Vector3(s*.0292,-.128,-.060),s);screw(f,Vector3(s*.0292,-.150,-.190),s);screw(f,Vector3(s*.0325,-.118,-.384),s)
	f.finish=F.RUBBER
	f.carve([[.340,-.187,.0205,.086],[.346,-.187,.0215,.088],[.366,-.187,.0215,.088],[.377,-.187,.0180,.082]],BLACK,3.2,26)
	barrel(f,[Vector2(-.34,.0290),Vector2(-.42,.0270),Vector2(-.60,.0235),Vector2(-.90,.0215),Vector2(-1.168,.0205),Vector2(-1.170,.0170),Vector2(-1.19,.0170)],PHOSPHATE)
	brake(f,-1.182,-1.29,.0270,3,BLACK)
	swivel(f,Vector3(0,-.170,-.735))

static func cairn(f:F)->void:
	var shell:=Color("6a6047")
	action(f,PHOSPHATE,.0345,-.022,-.352)
	rail(f,-.035,-.402,-.0555,BLACK)
	f.finish=F.POLYMER
	# Heavy thumbhole stock: broad benchrest fore-end and a raised cheek.
	f.carve([[-.024,-.152,.0290,.040],[-.050,-.152,.0350,.046],[-.215,-.150,.0365,.045],[-.224,-.156,.0390,.051],[-.370,-.156,.0390,.051],[-.385,-.149,.0400,.045],[-.560,-.146,.0425,.043],[-.785,-.143,.0415,.038],[-.830,-.139,.0370,.031],[-.846,-.136,.0300,.024]],shell,3.8,32)
	f.sweep([Vector3(0,-.150,-.035),Vector3(0,-.142,.040),Vector3(0,-.146,.120),Vector3(0,-.170,.215)],[Vector2(.0260,.036),Vector2(.0200,.0195),Vector2(.0220,.0230),Vector2(.0290,.050)],shell,3.,24)
	f.sweep([Vector3(0,-.272,-.092),Vector3(0,-.276,-.020),Vector3(0,-.262,.070),Vector3(0,-.232,.170),Vector3(0,-.215,.250)],[Vector2(.0200,.0130),Vector2(.0175,.0125),Vector2(.0185,.0150),Vector2(.0240,.0300),Vector2(.0290,.0420)],shell,2.8,20)
	f.carve([[.334,-.187,.0300,.088],[.300,-.187,.0305,.087],[.205,-.186,.0290,.076],[.180,-.186,.0230,.062]],shell,3.2,28)
	f.carve([[.290,-.086,.0210,.0120],[.276,-.083,.0260,.0180],[.096,-.083,.0260,.0180],[.080,-.090,.0200,.0110]],Color("2b2a24"),2.6,24)
	f.finish=F.POLYMER
	grip(f,shell,.045,.0255,shell.darkened(.33))
	trigger(f,-.194,BLACK)
	f.finish=F.STEEL
	for z in [.125,.240]:f.rod(Vector3(0,-.150,z),Vector3(0,-.092,z),.012,BRIGHT.darkened(.3))
	for s in [-1.,1.]:
		f.rod(Vector3(s*.0270,-.118,.180),Vector3(s*.0345,-.118,.180),.021,BLACK)
		for z in [-.065,-.200,-.400]:screw(f,Vector3(s*(.0352 if z>-.3 else .0400),-.150,z),s,.0068)
		# Recessed sling cups.
		f.rod(Vector3(s*.0410,-.143,-.640),Vector3(s*.0428,-.143,-.640),.022,BLACK)
		f.rod(Vector3(s*.0285,-.190,.262),Vector3(s*.0315,-.190,.262),.022,BLACK)
	f.finish=F.RUBBER
	for i in 3:f.carve([[.336+i*.007,-.187,.0305,.088],[.3405+i*.007,-.187,.0305,.088]],BLACK if i<2 else Color("3a3a36"),3.2,26)
	f.carve([[.357,-.187,.0310,.090],[.371,-.187,.0310,.090],[.379,-.187,.0270,.084]],BLACK,3.,26)
	var tube:=[Vector2(-.345,.0335),Vector2(-.43,.0330),Vector2(-.660,.0290),Vector2(-.664,.0290),Vector2(-.700,.0288),Vector2(-1.28,.0272),Vector2(-1.31,.0270),Vector2(-1.45,.0268),Vector2(-1.452,.0200),Vector2(-1.48,.0200)]
	barrel(f,tube,PHOSPHATE,8,.0052,-.70,-1.28)
	brake(f,-1.468,-1.61,.0385,4,BLACK)
	# Folded bipod: hinge block, two telescoping legs, springs and feet.
	f.finish=F.STEEL
	f.carve([[-.735,-.186,.0230,.0085],[-.812,-.186,.0230,.0085]],BLACK,4.,18)
	f.rod(Vector3(-.052,-.192,-.795),Vector3(.052,-.192,-.795),.017,BLACK)
	for s in [-1.,1.]:
		var top:=Vector3(s*.046,-.192,-.795)
		var end:=Vector3(s*.052,-.186,-1.095)
		f.carve([[0,0,0,0],[0,0,0,0]],BLACK,2.,8)
		f.rod(top,top.lerp(end,.58),.0195,BLACK.lightened(.05))
		f.rod(top.lerp(end,.55),end,.0135,BRIGHT.darkened(.2))
		f.rod(top.lerp(end,.55),top.lerp(end,.61),.024,BLACK)
		for j in 5:f.rod(top.lerp(end,.66+j*.055),top.lerp(end,.672+j*.055),.0152,BLACK)
		f.sweep([top+Vector3(-s*.014,.008,.010),top.lerp(end,.42)+Vector3(-s*.014,.006,0)],[Vector2(.0032,.0032)],BRIGHT.darkened(.4),2.,6)
		f.finish=F.RUBBER
		f.add("round",end,Vector3(.030,.034,.036),Color("101110"))
		f.finish=F.STEEL

static func body(style:int)->F:
	if !parts.has(style):
		var f:=draw(style,false)
		f.step_down(draw(style,true))
		parts[style]=f
	return parts[style]

static func draw(style:int,coarse:bool)->F:
	var f:=F.new()
	f.coarse=coarse
	match style:
		0:alder(f)
		1:merlin(f)
		_:cairn(f)
	scope(f,style,[.047,.052,.061][style])
	return f

# Bolt body, shroud, handle and knob about the pivot of the action.
static func bolt(style:int,skin:int)->Mesh:
	var key:=100+skin*10+style
	if parts.has(key):return parts[key]
	var f:=F.new()
	f.finish=F.STEEL
	var y:=BORE+.096
	var r:float=[.0215,.0225,.026][style]
	var steel:=BRIGHT if style!=1 else Color("5a5d5a")
	f.lathe([Vector2(.082,r*.55),Vector2(.078,r*.98),Vector2(.050,r*1.03),Vector2(.047,r*.90),Vector2(.040,r*.90),Vector2(.036,r)]+([Vector2(-.02,r),Vector2(-.158,r),Vector2(-.162,r*.9)]),Vector2(0,y),steel,32,8 if style else 0,.0022 if style else 0.,-.02,-.158)
	f.lathe([Vector2(.090,.006),Vector2(.0815,.006)],Vector2(0,y),Color("8f2f20") if style==1 else BRIGHT.darkened(.3),12)
	var tip:=Vector3(.112,-.047,.012)
	f.sweep([Vector3(.012,.002,.022),Vector3(.040,-.004,.022),Vector3(.066,-.015,.020),Vector3(.090,-.032,.016),tip],[Vector2(.0095,.0085),Vector2(.0088,.0078),Vector2(.0074,.0068),Vector2(.0062,.0060),Vector2(.0060,.0060)],steel.darkened(.12),2.6,14,Vector3.BACK)
	if style==0:f.add("round",tip+Vector3(.004,-.003,0),Vector3(.030,.030,.030),steel.darkened(.08))
	else:
		f.finish=F.RUBBER if style==1 else F.STEEL
		var axis:=Vector3(.74,-.62,-.12).normalized()
		var points:=[]
		var sizes:=[]
		for j in 10:
			var t:=j/9.
			points.append(tip+axis*(-.018+.045*t))
			var w:=(.0085+.0095*sin(PI*pow(t,1.35)*.92))*(.93 if j%2 else 1.)
			sizes.append(Vector2(w,w))
		f.sweep(points,sizes,Color("191b1a"),2.,16,Vector3.BACK)
	f.finish=F.STEEL
	f.dye(skin,true)
	parts[key]=f.bake(F.fabric(Kit.plain(skin)))
	return parts[key]

# Steel box magazine with the top round showing between the feed lips.
static func magazine(style:int,skin:int)->Mesh:
	var key:=105+skin*10+style
	if parts.has(key):return parts[key]
	var f:=F.new()
	f.finish=F.STEEL
	var h:float=[.040,.066,.080][style]
	var tone:Color=[BLUED,Color("23262a"),Color("2d2f2a")][style]
	var top:float=[.030,.050,.052][style]
	var low:=top-h*2.
	f.sweep([Vector3(0,top,-.002),Vector3(0,(top+low)*.5,0.),Vector3(0,low,-.006)],[Vector2(.0205,.0610),Vector2(.0225,.0615),Vector2(.0225,.0620)],tone,6.,28)
	for s in [-1.,1.]:
		for j in 4:f.sweep([Vector3(s*.0225,top-.016,-.036+j*.024),Vector3(s*.0225,low+.012,-.040+j*.024)],[Vector2(.0016,.0042)],tone.lightened(.05),2.5,8,Vector3.RIGHT)
		f.add("box",Vector3(s*.0165,top+.004,.016),Vector3(.005,.012,.070),tone)
	f.finish=F.POLYMER if style else F.STEEL
	f.sweep([Vector3(0,low+.004,-.006),Vector3(0,low+.001,-.006),Vector3(0,low-.009,-.006),Vector3(0,low-.012,-.006)],[Vector2(.0255,.0655),Vector2(.0275,.0680),Vector2(.0275,.0680),Vector2(.0240,.0640)],Color("17191a"),5.,28)
	f.finish=F.STEEL
	f.lathe([Vector2(.052,.0100),Vector2(.050,.0118),Vector2(-.012,.0112),Vector2(-.022,.0078),Vector2(-.034,.0076)],Vector2(.004,top+.008),BRASS,16)
	f.lathe([Vector2(-.034,.0070),Vector2(-.050,.0052),Vector2(-.061,.0016)],Vector2(.004,top+.008),Color("8a4f33"),14)
	f.dye(skin,true)
	parts[key]=f.bake(F.fabric(Kit.plain(skin)))
	return parts[key]
