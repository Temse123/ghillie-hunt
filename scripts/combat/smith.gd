extends RefCounted
# Three rifles drawn from real layouts: the M24A2 in its moulded stock, the Barrett
# MRAD with its one-piece alloy upper, and the AWM in its bolted thumbhole stock.
# One metre is about 1.55 units. All share the scope axis at the origin, the bore
# 93 mm below it and the muzzle toward -Z, and every part a hand touches sits in the
# same place on all three, whatever is fitted.
const F=preload("res://scripts/world/forge.gd")
const BORE=-.093
# Where the bare barrel ends, and the muzzle with the device each rifle comes with.
const TIP=[-1.30,-1.19,-1.47]
const LENGTH=[1.32,1.29,1.61]
const REACH=[0.,.17,-.15]
const OBJECTIVE=[.050,.055,.059]
const TUBE=[.0245,.0265,.0285]
const BLUED=Color("2b3034")
const PHOSPHATE=Color("3a3d3c")
const BRIGHT=Color("909691")
const BLACK=Color("15181a")
const BRASS=Color("8d7446")
# Moulded grey-green epoxy, flat dark earth and the British green.
const SHELL=[Color("3b3e36"),Color("736650"),Color("3e4635")]
# Bottom of each fore-end and where a bipod bolts on.
const PERCH=[Vector3(0,-.182,-.70),Vector3(0,-.178,-.755),Vector3(0,-.180,-.79)]
static var parts:=Shelf.new()

static func tip(style:int,build:int)->float:return TIP[style]+REACH[Parts.at(build,Parts.BARREL)]
static func length(style:int,build:int)->float:
	match Parts.at(build,Parts.MUZZLE):
		1:return -tip(style,build)+.285
		2:return -tip(style,build)+.150
	return LENGTH[style]-REACH[Parts.at(build,Parts.BARREL)]
# Tube radius, objective radius and the front edge of the scope.
static func glass(style:int,build:int)->Vector3:
	match Parts.at(build,Parts.OPTIC):
		1:return Vector3(TUBE[style]-.001,TUBE[style]*1.50,-.545)
		2:return Vector3(TUBE[style]+.002,minf(.064,OBJECTIVE[style]+.008),-.715)
	return Vector3(TUBE[style],OBJECTIVE[style],-.640)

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
	for i in 13:
		var t:=i/12.
		line.append(Vector3(0,-.148-.137*t,-.137+rake*t+.011*sin(t*PI)))
		# A slight palm swell and the flare at the heel.
		size.append(Vector2(half*(.93+.17*sin(t*PI)+.07*t*t),.036-.006*sin(t*PI)+.004*t))
	f.sweep(line,size,color,2.6,24)
	# Moulded panel with fine horizontal ribs on each side, and a cap below.
	f.finish=F.RUBBER
	for s in [-1.,1.]:
		for i in 15:
			var t:=.17+i*.049
			f.add("round",Vector3(s*half*(.935+.17*sin(t*PI)),-.148-.137*t,-.137+rake*t+.011*sin(t*PI)),Vector3(.0042,.0034,.050),panels)
	f.sweep([line[12]+Vector3(0,.004,0),line[12]+Vector3(0,-.006,.002)],[size[12]*1.03,size[12]*.97],panels,2.6,24)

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

static func scope(f:F,style:int,build:int,r:float)->void:
	f.finish=F.ANODIZED
	var shape:=glass(style,build)
	var t:=shape.x
	var o:=shape.y
	var end:=shape.z
	var skin:Color=[Color("1f2325"),Color("2a2b2a"),Color("23282a")][style]
	# Rubber brow, ocular bell, magnification ring, tube, objective bell.
	f.lathe([Vector2(.040,r*.985),Vector2(.033,r*1.005),Vector2(-.018,r*1.0),Vector2(-.024,r*.93),Vector2(-.030,r*.93),Vector2(-.034,r*.97),Vector2(-.058,r*.95),Vector2(-.092,lerpf(r,t,.62)),Vector2(-.112,t*1.16),Vector2(-.116,t*1.32),Vector2(-.138,t*1.32),Vector2(-.142,t),
		Vector2(-.40,t),Vector2(-.418,t*1.03),Vector2(lerpf(-.418,end,.25),lerpf(t,o,.42)),Vector2(lerpf(-.418,end,.47),lerpf(t,o,.86)),Vector2(lerpf(-.418,end,.58),o*.97),Vector2(end+.034,o*.985),Vector2(end+.030,o),Vector2(end,o),Vector2(end+.001,o*.93),Vector2(end+.012,o*.91)],Vector2.ZERO,skin,48)
	for j in 24:
		var a:=TAU*j/24.
		f.add("box",Vector3(cos(a),sin(a),0)*t*1.325+Vector3(0,0,-.127),Vector3(.0042,.0032,.019),skin.lightened(.05),Basis(Vector3.BACK,a))
	f.rod(Vector3(0,t*1.3,-.127),Vector3(0,t*1.85,-.127),.010,skin)
	# Machined edges, recessed index line and focus scale on the ocular.
	f.finish=F.STEEL
	for z in [.031,-.018,-.058,end+.028]:
		var radius:float=o if z<-.4 else r*(.962 if z<-.05 else 1.008)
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
	for z in [-.198,-.375]:
		f.lathe([Vector2(z+.0165,t*1.07),Vector2(z+.0145,t*1.19),Vector2(z-.0145,t*1.19),Vector2(z-.0165,t*1.07)],Vector2.ZERO,PHOSPHATE,28)
		f.carve([[z+.0145,-t-.012,.0185,.0165],[z-.0145,-t-.012,.0185,.0165]],PHOSPHATE,5.,16)
		for s in [-1.,1.]:
			f.add("box",Vector3(s*(t*1.22),0,z),Vector3(.010,.014,.028),PHOSPHATE)
			for off in [-.0085,.0085]:f.rod(Vector3(s*t*1.23,.006,z+off),Vector3(s*t*1.23,.010,z+off),.0068,BRIGHT.darkened(.35))
			screw(f,Vector3(s*.0185,-t-.017,z),s,.0056)
	f.finish=F.LENS
	f.add("round",Vector3(0,0,.054),Vector3(r*1.52,r*1.52,.011),Color(r*10.,.25,.28))
	f.add("round",Vector3(0,0,end+.014),Vector3(o*1.84,o*1.84,.012),Color(o*.9/.101,.12,.11))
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

# Turned barrel, with eight flutes between the thick part and the crown if asked.
static func barrel(f:F,rows:Array,color:Color,fluted:bool=false,to:float=0.)->void:
	f.finish=F.STEEL
	if fluted and to==0.:
		var end:float=rows[-1].x
		to=end+.15
		rows=rows.duplicate()
		var at:=func(z:float)->float:
			for i in rows.size()-1:
				if z<=rows[i].x and z>=rows[i+1].x:return lerpf(rows[i].y,rows[i+1].y,(rows[i].x-z)/maxf(.0001,rows[i].x-rows[i+1].x))
			return rows[-1].y
		var from:=minf(-.56,lerpf(rows[0].x,end,.35))
		for z in [from,from-.022,to,to-.022]:rows.append(Vector2(z,at.call(z)))
		rows.sort_custom(func(a,b):return a.x>b.x)
		f.lathe(rows,Vector2(0,BORE),color,64,8,.0046,from-.021,to-.001)
		return
	f.lathe(rows,Vector2(0,BORE),color,64 if fluted else 32,8 if fluted else 0,.0050,-.624,to-.001)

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

# Side of a rectangular receiver with cut corners, seen from the back.
static func billet(top:float,low:float,half:float,cut:float,shelf:float)->Array:
	return [Vector2(half,low+cut*.7),Vector2(half,top-cut),Vector2(shelf,top),Vector2(-shelf,top),Vector2(-half,top-cut),Vector2(-half,low+cut*.7),Vector2(-half+cut*.7,low),Vector2(half-cut*.7,low)]
static func slab(f:F,color:Color,rows:Array)->void:
	f.hull(rows.map(func(r):return PackedVector3Array(r[1].map(func(q):return Vector3(q.x,q.y,r[0])))),color)
# The same receiver where the right side is milled away for the ejection port.
static func ported(f:F,color:Color,from:float,to:float,b:Array,sill:float)->void:
	var way:=[b[2],b[3],b[4],b[5],b[6],b[7],b[0],Vector2(b[0].x,sill)]
	var rings:=[]
	for z in [from,to]:
		var ring:=PackedVector3Array()
		for q in way:ring.append(Vector3(q.x,q.y,z))
		for i in range(way.size()-1,-1,-1):ring.append(Vector3(way[i].x*.78,BORE+(way[i].y-BORE)*.78,z))
		rings.append(ring)
	f.hull(rings,color,false)

static func cheek(f:F,from:float,to:float,top:float,half:float,color:Color)->void:
	f.finish=F.POLYMER
	f.flow([[from,top-.012,top-.040,half*.72,2.6],[from-.012,top-.002,top-.046,half*.96,2.6],[lerpf(from,to,.5),top,top-.048,half,2.6],[to+.014,top-.003,top-.046,half*.95,2.6],[to,top-.016,top-.040,half*.66,2.6]],color,24,4)

static func wheel(f:F,z:float,y:float,r:float,color:Color)->void:
	f.finish=F.STEEL
	f.lathe([Vector2(z+.0050,r*.9),Vector2(z+.0035,r),Vector2(z-.0035,r),Vector2(z-.0050,r*.9)],Vector2(0,y),color,48,16,.0016,z+.0036,z-.0036)

static func pad(f:F,from:float,to:float,top:float,low:float,half:float)->void:
	f.finish=F.RUBBER
	f.flow([[to,top-.008,low+.008,half*.86,3.2],[to-.006,top,low,half,3.2],[from+.004,top,low,half,3.2],[from,top-.002,low+.002,half*.97,3.2]],BLACK,30,2)
	if f.coarse:return
	for i in 8:f.add("box",Vector3(0,lerpf(top,low,(i+1)/9.),to-.0002),Vector3(half*1.5,.0042,.0022),BLACK.lightened(.06))

# Remington 700 action in a moulded epoxy stock with an adjustable butt.
static func alder(f:F,build:int)->void:
	var shell:Color=SHELL[0]
	f.finish=F.POLYMER
	f.flow([[.334,-.130,-.268,.0265,2.7],[.300,-.128,-.264,.0285,2.6],[.215,-.128,-.250,.0285,2.5],[.130,-.131,-.236,.0270,2.4],[.065,-.137,-.229,.0245,2.3],[.020,-.143,-.236,.0228,2.2],[-.012,-.141,-.258,.0228,2.2],
		[-.045,-.134,-.283,.0235,2.3],[-.075,-.127,-.290,.0240,2.4],[-.103,-.122,-.287,.0246,2.4],[-.122,-.120,-.266,.0256,2.5],[-.136,-.119,-.222,.0280,2.6],[-.150,-.118,-.190,.0305,2.8],[-.200,-.117,-.185,.0325,3.0],
		[-.300,-.116,-.187,.0340,3.0],[-.390,-.115,-.190,.0355,3.0],[-.445,-.113,-.193,.0405,3.2],[-.600,-.112,-.188,.0415,3.2],[-.725,-.112,-.181,.0405,3.2],[-.768,-.114,-.172,.0365,3.0],[-.785,-.122,-.158,.0270,2.6]],shell,34)
	# Pebbled grip areas are moulded into the wrist and the fore-end.
	if !f.coarse:
		f.finish=F.RUBBER
		for s in [-1.,1.]:
			for i in 9:
				for j in 6:
					var y:=-.186-.0120*j-(i%2)*.006
					f.add("ball",Vector3(s*.0236,y,-.108+i*.0078),Vector3(.0024,.0044,.0044),shell.darkened(.16))
	cheek(f,.290,.106,-.100,.0270,shell.darkened(.08))
	f.finish=F.STEEL
	for z in [.140,.235]:f.rod(Vector3(0,-.150,z),Vector3(0,-.120,z),.011,BRIGHT.darkened(.35))
	for s in [-1.,1.]:f.rod(Vector3(s*.0270,-.150,.188),Vector3(s*.0330,-.150,.188),.019,BLACK)
	# Two knurled rings set the length of pull.
	f.rod(Vector3(0,-.196,.330),Vector3(0,-.196,.362),.022,BRIGHT.darkened(.35))
	wheel(f,.3405,-.196,.0235,BLACK);wheel(f,.3520,-.196,.0235,BLACK)
	pad(f,.3575,.379,-.122,-.272,.0285)
	action(f,BLUED,.0285,-.036,-.342)
	# Recoil lug, one-piece mount across both rings, and its screws.
	f.lathe([Vector2(-.338,.0325),Vector2(-.349,.0325)],Vector2(0,BORE),BLUED,32)
	rail(f,-.040,-.432,-.0610,BLACK)
	# Bottom metal with the magazine well and both action screws.
	f.finish=F.STEEL
	f.plate(F.outline([[-.128,-.180,.004],[-.128,-.193,.004],[-.214,-.193,.004],[-.220,-.205,.004],[-.374,-.205,.004],[-.380,-.193,.004],[-.424,-.196,.004],[-.424,-.184,.004]]),.0265,.004,BLUED)
	for z in [-.139,-.404]:
		f.rod(Vector3(0,-.190,z),Vector3(0,-.1975,z),.012,BRIGHT.darkened(.4))
	trigger(f,-.188,BLUED)
	var end:=tip(0,build)
	barrel(f,[Vector2(-.345,.0262),Vector2(-.415,.0262),Vector2(-.470,.0240),Vector2(lerpf(-.47,end,.5),.0212),Vector2(end+.030,.0188),Vector2(end+.0295,.0158),Vector2(end,.0158)],BLUED,Parts.at(build,Parts.BARREL)==2)
	if Parts.at(build,Parts.MUZZLE)==0:
		# Knurled cap over the muzzle thread, open in the middle.
		f.lathe([Vector2(end+.0285,.0172),Vector2(end+.027,.0186),Vector2(end-.016,.0186),Vector2(end-.020,.0160)],Vector2(0,BORE),BLUED,48,16,.0009,end+.022,end-.010)
		bore(f,end-.020,.0072)
	for z in [-.560,-.665]:swivel_stud(f,Vector3(0,-.187 if z>-.6 else -.183,z))
	swivel_stud(f,Vector3(0,-.246,.235))

static func swivel_stud(f:F,at:Vector3)->void:
	f.finish=F.STEEL
	f.rod(at+Vector3.UP*.006,at+Vector3.DOWN*.007,.0075,BLUED)
	f.add("round",at+Vector3.DOWN*.010,Vector3(.0062,.011,.011),BLUED)

# Barrett MRAD: a one-piece extruded upper over a small lower, and a folding stock.
static func merlin(f:F,build:int)->void:
	var earth:Color=SHELL[1]
	var back:=billet(-.0655,-.142,.0315,.026,.0135)
	var fore:=billet(-.0655,-.178,.0345,.029,.0135)
	f.finish=F.ANODIZED
	slab(f,earth,[[.012,billet(-.070,-.138,.0285,.024,.0125)],[.006,back],[-.150,back]])
	ported(f,earth,-.150,-.292,back,-.118)
	slab(f,earth,[[-.292,back],[-.384,back],[-.400,fore],[-.796,fore],[-.802,billet(-.070,-.174,.0315,.027,.0125)]])
	f.finish=F.STEEL
	f.lathe([Vector2(-.291,.0235),Vector2(-.293,.0235)],Vector2(0,BORE),BLACK,20)
	f.lathe([Vector2(-.8015,.0270),Vector2(-.8025,.0270)],Vector2(0,BORE),Color("070808"),28)
	rail(f,.000,-.796,-.0625,earth.darkened(.10))
	# Accessory slots along the flats and the lower corners, each with a milled rim.
	for i in 7:
		var z:=-.440-i*.050
		for s in [-1.,1.]:
			for row in [[Vector3(s*.0345,-.1215,z),0.],[Vector3(s*.0265,-.1685,z),-s*.72]]:
				if row[1]!=0. and i%2:continue
				slot(f,row[0],row[1],s,.0165,.0058,earth.darkened(.28))
	# Cooling holes high on the shoulders.
	for i in 6:
		for s in [-1.,1.]:slot(f,Vector3(s*.0252,-.0785,-.465-i*.050),s*.80,s,.0095,.0042,earth.darkened(.28))
	f.finish=F.ANODIZED
	f.plate(F.outline([[.014,-.136,.004],[.014,-.168,.008],[-.050,-.180,.02],[-.212,-.180,.008],[-.226,-.214,.006],[-.374,-.214,.006],[-.384,-.184,.01],[-.404,-.166,.01],[-.404,-.136,.004]]),.0300,.0045,earth.darkened(.05))
	# The flared lip round the magazine, cut-outs on its sides, catch and safety.
	f.plate(F.outline([[-.217,-.206,.003],[-.217,-.218,.003],[-.381,-.218,.003],[-.381,-.206,.003]]),.0335,.003,earth.darkened(.12))
	f.finish=F.STEEL
	for s in [-1.,1.]:
		for z in [-.045,-.196,-.392]:screw(f,Vector3(s*.0300,-.156,z),s,.0068)
		f.rod(Vector3(s*.0295,-.160,-.100),Vector3(s*.0335,-.160,-.100),.017,BLACK)
		f.plate(F.outline([[-.098,-.155,.002],[-.098,-.163,.003],[-.066,-.170,.003],[-.066,-.164,.003]]),.0016,.0006,BLACK,[],s*.0345)
		f.plate(F.outline([[-.232,-.160,.004],[-.232,-.192,.004],[-.368,-.192,.004],[-.368,-.160,.004]]),.0007,.0006,earth.darkened(.16),[],s*.0301)
	grip(f,BLACK.lightened(.05),.050,.0235,Color("232625"))
	trigger(f,-.178,BLACK)
	# Hinge with its pin and latch button, then the stock itself.
	f.finish=F.STEEL
	f.plate(F.outline([[.050,-.110,.006],[.008,-.106,.006],[.008,-.168,.006],[.050,-.166,.006]]),.0240,.003,BLACK)
	f.rod(Vector3(-.0270,-.172,.030),Vector3(-.0270,-.104,.030),.015,BLACK.lightened(.06))
	f.rod(Vector3(.0230,-.138,.030),Vector3(.0275,-.138,.030),.018,BRIGHT.darkened(.55))
	f.finish=F.POLYMER
	f.plate(F.outline([[.316,-.112,.008],[.048,-.112,.006],[.048,-.166,.010],[.092,-.180,.05],[.232,-.236,.05],[.268,-.272,.012],[.316,-.272,.008]]),.0185,.0060,earth,[F.outline([[.096,-.143,.008],[.262,-.143,.014],[.272,-.176,.014],[.262,-.222,.020],[.226,-.204,.030],[.110,-.160,.020]])])
	cheek(f,.286,.106,-.086,.0235,earth.darkened(.10))
	f.finish=F.STEEL
	for z in [.130,.235]:f.rod(Vector3(0,-.126,z),Vector3(0,-.104,z),.011,BRIGHT.darkened(.4))
	for s in [-1.,1.]:
		f.rod(Vector3(s*.0180,-.126,.182),Vector3(s*.0235,-.126,.182),.018,BLACK)
		f.rod(Vector3(s*.0180,-.250,.292),Vector3(s*.0205,-.250,.292),.016,BLACK)
	for y in [-.150,-.234]:f.rod(Vector3(0,y,.300),Vector3(0,y,.350),.013,BRIGHT.darkened(.3))
	f.finish=F.POLYMER
	f.plate(F.outline([[.358,-.108,.006],[.334,-.108,.006],[.334,-.274,.006],[.358,-.274,.006]]),.0195,.004,earth.darkened(.08))
	pad(f,.357,.379,-.106,-.276,.0215)
	var end:=tip(1,build)
	barrel(f,[Vector2(-.60,.0235),Vector2(-.80,.0230),Vector2(end+.026,.0205),Vector2(end+.0255,.0170),Vector2(end,.0170)],PHOSPHATE,Parts.at(build,Parts.BARREL)==2)
	if Parts.at(build,Parts.MUZZLE)==0:brake(f,end+.020,end-.100,.0262,3,BLACK)
	swivel_stud(f,Vector3(0,-.178,-.700))

# A rounded slot let into a flat, on the side s and rolled by `turn` about the bore.
static func slot(f:F,at:Vector3,turn:float,s:float,half:float,tall:float,rim:Color)->void:
	if f.coarse:return
	var b:=Basis(Vector3.BACK,turn)
	var out:=b*Vector3(s,0,0)
	for layer in [[1.18,.0006,rim,F.ANODIZED],[1.,.0011,Color("060707"),F.RUBBER]]:
		f.finish=layer[3]
		var wide:float=tall*layer[0]
		var line:=[]
		var size:=[]
		for j in 9:
			var t:=-1.+j*.25
			line.append(at+out*(layer[1]-.0012)+Vector3(0,0,-t*half*(1.+.10*(layer[0]-1.)*5.)))
			size.append(Vector2(.0012,maxf(.0004,wide*sqrt(maxf(0.,1.-pow(maxf(0.,(absf(t)-.62)/.38),2.))))))
		f.sweep(line,size,layer[2],4.,8,out)

# Accuracy International AWM: two moulded halves bolted to a chassis.
static func cairn(f:F,build:int)->void:
	var green:Color=SHELL[2]
	var box:=billet(-.0620,-.128,.0310,.017,.0165)
	f.finish=F.STEEL
	slab(f,PHOSPHATE,[[-.018,billet(-.066,-.126,.0280,.015,.0150)],[-.024,box],[-.150,box]])
	ported(f,PHOSPHATE,-.150,-.292,box,-.112)
	slab(f,PHOSPHATE,[[-.292,box],[-.372,box],[-.376,billet(-.066,-.124,.0270,.015,.0140)]])
	f.lathe([Vector2(-.291,.0240),Vector2(-.293,.0240)],Vector2(0,BORE),BLACK,20)
	rail(f,-.030,-.372,-.0590,BLACK)
	f.finish=F.POLYMER
	f.plate(F.outline([[.338,-.110,.008],[.122,-.110,.030],[.010,-.122,.030],[-.030,-.122,.006],[-.420,-.118,.006],[-.420,-.192,.006],[-.392,-.196,.006],[-.384,-.214,.006],[-.220,-.214,.006],[-.210,-.194,.008],[-.156,-.192,.014],[-.146,-.240,.05],[-.134,-.292,.014],[-.054,-.304,.018],[.050,-.262,.060],[.190,-.262,.050],[.262,-.280,.030],[.338,-.280,.008]]),.0300,.0125,green,[F.outline([[-.078,-.158,.020],[.060,-.150,.030],[.108,-.176,.030],[.084,-.222,.030],[.020,-.238,.030],[-.052,-.264,.014]])])
	# The fore-end is broader than the butt, flat below and tapered to the front.
	f.flow([[-.196,-.117,-.193,.0300,5.],[-.230,-.116,-.194,.0385,5.],[-.420,-.116,-.194,.0405,5.],[-.640,-.115,-.188,.0405,5.],[-.805,-.115,-.181,.0385,5.],[-.838,-.118,-.174,.0345,4.],[-.852,-.126,-.162,.0270,3.]],green,36,2)
	cheek(f,.318,.130,-.092,.0285,green.darkened(.06))
	# Six bolts a side hold the halves together.
	for s in [-1.,1.]:
		for at in [Vector3(.0300,-.158,.290),Vector3(.0300,-.238,.290),Vector3(.0300,-.140,.045),Vector3(.0300,-.160,-.120),Vector3(.0300,-.262,-.095),Vector3(.0398,-.152,-.250),Vector3(.0403,-.152,-.410),Vector3(.0400,-.150,-.600)]:
			screw(f,Vector3(s*at.x,at.y,at.z),s,.0070)
		f.rod(Vector3(s*.0395,-.150,-.700),Vector3(s*.0412,-.150,-.700),.024,BLACK)
		f.rod(Vector3(s*.0298,-.198,.262),Vector3(s*.0312,-.198,.262),.024,BLACK)
	if !f.coarse:
		# Stippled grip panels.
		f.finish=F.RUBBER
		for s in [-1.,1.]:
			for i in 8:
				for j in 9:
					var t:=.16+j*.088
					f.add("ball",Vector3(s*.0300,-.165-.125*t,-.132+.030*t+(i-3.5)*.0062+(j%2)*.0031),Vector3(.0026,.0040,.0040),green.darkened(.20))
	f.finish=F.STEEL
	f.plate(F.outline([[-.212,-.208,.003],[-.212,-.220,.003],[-.388,-.220,.003],[-.388,-.208,.003]]),.0290,.003,BLACK)
	trigger(f,-.191,BLACK)
	# Spacers and the soft butt pad.
	f.finish=F.POLYMER
	for i in 3:f.plate(F.outline([[.3445+i*.0068,-.110,.004],[.3390+i*.0068,-.110,.004],[.3390+i*.0068,-.280,.004],[.3445+i*.0068,-.280,.004]]),.0298,.0015,BLACK.lightened(.05))
	pad(f,.3585,.379,-.108,-.282,.0305)
	var end:=tip(2,build)
	var rows:=[Vector2(-.370,.0300),Vector2(-.455,.0300),Vector2(-.560,.0275),Vector2(-.605,.0272),Vector2(-.625,.0272),Vector2(end+.190,.0240),Vector2(end+.165,.0240),Vector2(end+.030,.0236),Vector2(end+.0295,.0195),Vector2(end,.0195)]
	barrel(f,rows,PHOSPHATE,true,end+.190)
	if Parts.at(build,Parts.MUZZLE)==0:brake(f,end+.022,end-.140,.0315,4,BLACK)

# What screws on in place of the rifle's own muzzle device.
static func muzzle(f:F,style:int,build:int)->void:
	var end:=tip(style,build)
	var at:=Vector2(0,BORE)
	match Parts.at(build,Parts.MUZZLE):
		1:
			var r:float=[.0300,.0300,.0350][style]
			var far:=end-.285
			f.finish=F.STEEL
			# Quick-detach collar, plain tube with two weld rings and a fluted end cap.
			f.lathe([Vector2(end+.034,r*.72),Vector2(end+.031,r*.80),Vector2(end-.006,r*.80)],at,BLACK,56,14,.0014,end+.031,end-.006)
			f.lathe([Vector2(end-.004,r*.84),Vector2(end-.012,r),Vector2(end-.050,r),Vector2(end-.0505,r*.985),Vector2(end-.053,r*.985),Vector2(end-.0535,r),Vector2(far+.040,r),Vector2(far+.0395,r*.985),Vector2(far+.037,r*.985),Vector2(far+.0365,r),Vector2(far+.005,r),Vector2(far,r*.88)],at,Color("26292a"),40)
			for j in 6:
				var a:=TAU*j/6.
				f.add("box",Vector3(cos(a)*r*.70,BORE+sin(a)*r*.70,far),Vector3(r*.26,.0050,.0024),BLACK,Basis(Vector3.BACK,a))
			bore(f,far,.0100 if style==2 else .0084)
		2:
			var r:float=[.0300,.0300,.0350][style]
			f.finish=F.STEEL
			var far:=end-.150
			f.lathe([Vector2(end+.028,r*.70),Vector2(end+.020,r*.78),Vector2(end-.012,r*.78)],at,PHOSPHATE,32)
			# A wide flat body with three swept baffles, open right through to both sides.
			for i in 4:
				var z:=end-.014-i*.0410
				var w:=r*(1.75-.10*i)
				f.plate(F.outline([[z,BORE+r*.92,.004],[z-.0135,BORE+r*.92,.004],[z-.0135,BORE-r*.92,.004],[z,BORE-r*.92,.004]]),w,.0035,PHOSPHATE)
				for s in [-1.,1.]:f.add("box",Vector3(s*w*.86,BORE,z-.001),Vector3(.016,r*1.7,.010),PHOSPHATE,Basis(Vector3.UP,s*.55))
			for s in [-1.,1.]:
				f.plate(F.outline([[end-.010,BORE+s*r*.80,.001],[far+.004,BORE+s*r*.80,.001],[far+.004,BORE+s*r*.94,.001],[end-.010,BORE+s*r*.94,.001]]),r*.62,.001,PHOSPHATE)
			bore(f,far-.0012,.0120)

static func support(f:F,style:int,build:int)->void:
	var at:Vector3=PERCH[style]
	match Parts.at(build,Parts.SUPPORT):
		1:
			f.finish=F.ANODIZED
			f.plate(F.outline([[at.z+.040,at.y+.004,.003],[at.z+.034,at.y-.014,.006],[at.z-.034,at.y-.014,.006],[at.z-.040,at.y+.004,.003]]),.0215,.003,BLACK)
			f.rod(Vector3(-.046,at.y-.020,at.z),Vector3(.046,at.y-.020,at.z),.0165,BLACK.lightened(.04))
			for s in [-1.,1.]:f.rod(Vector3(s*.0215,at.y-.006,at.z+.018),Vector3(s*.0330,at.y-.006,at.z+.018),.016,BRIGHT.darkened(.55))
		2:
			var z:float=-.475
			var low:float=[-.192,-.178,-.192][style]
			f.finish=F.POLYMER
			f.plate(F.outline([[z+.050,low+.006,.003],[z+.044,low-.008,.006],[z+.012,low-.018,.020],[z-.010,low-.054,.012],[z-.030,low-.056,.010],[z-.050,low-.012,.014],[z-.056,low+.006,.003]]),.0175,.006,BLACK.lightened(.03))

# Both legs of the bipod about their hinge, folded forward along the barrel.
static func legs(style:int,skin:int)->Mesh:
	var key:=500000+skin*4+style
	if parts.has(key):return parts.fetch(key)
	var f:=F.new()
	for s in [-1.,1.]:
		var top:=Vector3(s*.040,0,0)
		var end:=Vector3(s*.088,.002,-.255)
		f.finish=F.ANODIZED
		f.rod(top,top.lerp(end,.60),.0190,BLACK.lightened(.05))
		f.add("round",top,Vector3(.026,.030,.030),BLACK)
		f.finish=F.STEEL
		f.rod(top.lerp(end,.55),end,.0130,BRIGHT.darkened(.3))
		f.rod(top.lerp(end,.56),top.lerp(end,.63),.0235,BLACK)
		for j in 5:f.rod(top.lerp(end,.68+j*.05),top.lerp(end,.692+j*.05),.0146,BLACK)
		f.finish=F.RUBBER
		f.add("round",end,Vector3(.028,.032,.032),Color("101110"))
	tint(f,skin)
	return parts.keep(key,f.bake(F.fabric(Kit.plain(skin))))

static func body(style:int,build:int=0)->F:
	# The magazine is a mesh of its own, so it makes no other body.
	build=Parts.with(build,Parts.MAGAZINE,0)
	var key:=build*4+style+1000000
	if !parts.has(key):
		var f:=draw(style,build,false)
		f.step_down(draw(style,build,true))
		return parts.keep(key,f)
	return parts.fetch(key)

static func draw(style:int,build:int,coarse:bool)->F:
	var f:=F.new()
	f.coarse=coarse
	match style:
		0:alder(f,build)
		1:merlin(f,build)
		_:cairn(f,build)
	muzzle(f,style,build)
	support(f,style,build)
	scope(f,style,build,[.047,.052,.061][style])
	return f

# One-colour suits dye the whole rifle. On the others steel stays steel, a little
# toned down, and stocks, chassis and scope are painted to match.
static func tint(f:F,skin:int)->void:
	if skin>=Kit.BARE:return
	if Kit.plain(skin):f.dye(skin,true);return
	for i in f.colors.size():
		var c:=f.colors[i]
		if c.a>.35 and c.a<.45 or c.get_luminance()<.035:continue
		var paint:=Kit.coat(skin,c)
		if absf(c.a-F.STEEL)<.01:f.colors[i]=Color(c.lerp(paint,.30),c.a)
		else:f.colors[i]=Color(paint,F.PAINT if c.a>.61 and c.a<.71 else c.a)

# Bolt body, shroud, handle and knob about the pivot of the action.
static func bolt(style:int,skin:int)->Mesh:
	var key:=100+skin*40+style
	if parts.has(key):return parts.fetch(key)
	var f:=F.new()
	f.finish=F.STEEL
	var y:=BORE+.096
	var r:float=[.0215,.0225,.026][style]
	var steel:=BRIGHT if style!=1 else Color("5a5d5a")
	f.lathe([Vector2(.082,r*.55),Vector2(.078,r*.98),Vector2(.050,r*1.03),Vector2(.047,r*.90),Vector2(.040,r*.90),Vector2(.036,r)]+([Vector2(-.02,r),Vector2(-.158,r),Vector2(-.162,r*.9)]),Vector2(0,y),steel,32,8 if style else 0,.0022 if style else 0.,-.02,-.158)
	f.lathe([Vector2(.090,.006),Vector2(.0815,.006)],Vector2(0,y),Color("8f2f20") if style==1 else BRIGHT.darkened(.3),12)
	var tip:=Vector3(.112,-.047,.012)
	f.sweep([Vector3(.012,.002,.022),Vector3(.040,-.004,.022),Vector3(.066,-.015,.020),Vector3(.090,-.032,.016),tip],[Vector2(.0095,.0085),Vector2(.0088,.0078),Vector2(.0074,.0068),Vector2(.0062,.0060),Vector2(.0060,.0060)],steel.darkened(.12),2.6,14,Vector3.BACK)
	if style==0:f.add("round",tip+Vector3(.004,-.003,0),Vector3(.029,.034,.029),steel.darkened(.08),Basis(Vector3.BACK,.9))
	elif style==2:
		f.finish=F.POLYMER
		f.add("round",tip+Vector3(.003,-.003,0),Vector3(.037,.037,.037),Color("1b1d1c"))
	else:
		f.finish=F.ANODIZED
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
	tint(f,skin)
	return parts.keep(key,f.bake(F.fabric(Kit.plain(skin))))

# Steel box magazine with the top round showing between the feed lips.
static func magazine(style:int,skin:int,kind:int=0)->Mesh:
	var key:=110+skin*40+style+kind*4
	if parts.has(key):return parts.fetch(key)
	var f:=F.new()
	f.finish=F.STEEL
	var h:float=[.040,.066,.080][style]
	var tone:Color=[BLUED,Color("23262a"),Color("2d2f2a")][style]
	var top:float=[.030,.050,.052][style]
	# The bigger magazine is longer below the well, where no hand or hinge is.
	var low:=top-h*2.-(.034 if kind==1 else 0.)
	f.sweep([Vector3(0,top,-.002),Vector3(0,(top+low)*.5,0.),Vector3(0,low,-.006)],[Vector2(.0205,.0610),Vector2(.0225,.0615),Vector2(.0225,.0620)],tone,6.,28)
	for s in [-1.,1.]:
		for j in 4:f.sweep([Vector3(s*.0225,top-.016,-.036+j*.024),Vector3(s*.0225,low+.012,-.040+j*.024)],[Vector2(.0016,.0042)],tone.lightened(.05),2.5,8,Vector3.RIGHT)
		f.add("box",Vector3(s*.0165,top+.004,.016),Vector3(.005,.012,.070),tone)
	f.finish=F.POLYMER if style else F.STEEL
	f.sweep([Vector3(0,low+.004,-.006),Vector3(0,low+.001,-.006),Vector3(0,low-.009,-.006),Vector3(0,low-.012,-.006)],[Vector2(.0255,.0655),Vector2(.0275,.0680),Vector2(.0275,.0680),Vector2(.0240,.0640)],Color("17191a"),5.,28)
	if kind==2:
		# A moulded loop on the floorplate to hook a finger through.
		f.finish=F.RUBBER
		var loop:=[]
		for j in 13:
			var a:=PI*j/12.
			loop.append(Vector3(0,low-.008-.030*sin(a),-.006+.034*cos(a)))
		f.sweep(loop,[Vector2(.0105,.0034)],Color("222524"),3.,10)
	f.finish=F.STEEL
	f.lathe([Vector2(.052,.0100),Vector2(.050,.0118),Vector2(-.012,.0112),Vector2(-.022,.0078),Vector2(-.034,.0076)],Vector2(.004,top+.008),BRASS,16)
	f.lathe([Vector2(-.034,.0070),Vector2(-.050,.0052),Vector2(-.061,.0016)],Vector2(.004,top+.008),Color("8a4f33"),14)
	tint(f,skin)
	return parts.keep(key,f.bake(F.fabric(Kit.plain(skin))))
