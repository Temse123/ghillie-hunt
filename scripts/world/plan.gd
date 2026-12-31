class_name FieldPlan
extends RefCounted
# Map#4 follows a hand-drawn plan. Every place below is in pixels of that
# drawing, so a spot read off the picture can be typed straight in. The drawing
# is as wide as the field, whatever its size.
const MIDDLE=Vector2(668,463)
const WIDTH=1170.
const ROUND=46.
const OUTLINE=[Vector2(85,163),Vector2(1188,139),Vector2(1253,680),Vector2(1190,712),Vector2(720,763),Vector2(380,781),Vector2(160,788),Vector2(108,610),Vector2(83,350)]
# Green: dense woods, along a line with a reach to each side.
const WOODS=[[Vector2(135,245),Vector2(400,226),Vector2(650,208),Vector2(900,212),Vector2(1120,215)],[Vector2(1118,225),Vector2(1138,330),Vector2(1160,450),Vector2(1165,580),Vector2(1183,655)]]
const WOODS_REACH=50.
# Brown: slightly dense patches of trees. Middle and radius.
const PATCHES=[Vector3(455,405,48),Vector3(833,378,52),Vector3(488,680,45)]
# Yellow: the flower field.
const FLOWERS=[Vector2(835,500),Vector2(880,462),Vector2(1040,474),Vector2(1078,560),Vector2(1098,630),Vector2(1080,700),Vector2(890,712),Vector2(824,682),Vector2(850,610)]
# Dark red: four very tall sniping towers.
const TOWERS=[Vector2(709,298),Vector2(1072,452),Vector2(145,562),Vector2(343,738)]
# Black boxes: middle and size. The first is the large building marked H, the
# last three are the farm.
const HOUSES=[[Vector2(201,405),Vector2(45,41)],[Vector2(201,346),Vector2(38,24)],[Vector2(260,370),Vector2(24,22)],[Vector2(300,368),Vector2(31,20)],[Vector2(249,418),Vector2(24,20)],[Vector2(303,417),Vector2(28,20)],[Vector2(194,461),Vector2(21,25)],[Vector2(238,461),Vector2(32,22)],[Vector2(304,459),Vector2(36,24)],[Vector2(956,312),Vector2(31,19)],[Vector2(1004,336),Vector2(24,21)],[Vector2(954,356),Vector2(28,25)],[Vector2(998,391),Vector2(26,26)],[Vector2(951,405),Vector2(21,25)],[Vector2(596,595),Vector2(48,30)],[Vector2(768,601),Vector2(48,34)],[Vector2(679,648),Vector2(38,33)]]
const FARM=14
# Level ground under the two groups of houses: middle and half size.
const YARDS=[[Vector2(251,405),Vector2(78,78)],[Vector2(977,358),Vector2(46,66)]]
const PATHS=[
	[Vector2(226,393),Vector2(330,394),Vector2(400,470),Vector2(560,505),Vector2(700,470),Vector2(850,436),Vector2(925,425),Vector2(927,330),Vector2(925,280)],
	[Vector2(560,505),Vector2(640,560),Vector2(700,606),Vector2(740,650),Vector2(815,664)],
	[Vector2(700,606),Vector2(620,640),Vector2(540,610),Vector2(420,610),Vector2(365,705)],
	[Vector2(700,470),Vector2(688,400),Vector2(709,330)],
	[Vector2(925,425),Vector2(1040,440)],
	[Vector2(338,394),Vector2(340,500),Vector2(180,540)],
	[Vector2(709,330),Vector2(560,252),Vector2(390,250),Vector2(215,262),Vector2(150,330),Vector2(152,430),Vector2(168,535)],
	[Vector2(925,280),Vector2(1060,262),Vector2(1105,340),Vector2(1128,480),Vector2(1125,600),Vector2(1118,672),Vector2(960,690)],
	[Vector2(960,436),Vector2(972,560),Vector2(960,690)]]
# Gentle rises that break the long views across the open middle: middle, reach
# in pixels, height in metres on the middle size.
const RISES=[[Vector2(585,430),Vector2(62,34),3.3],[Vector2(770,520),Vector2(44,52),3.0],[Vector2(405,545),Vector2(58,30),2.9],[Vector2(640,345),Vector2(46,24),2.2],[Vector2(880,425),Vector2(26,40),1.7],[Vector2(600,705),Vector2(66,26),2.8],[Vector2(240,640),Vector2(70,46),3.1],[Vector2(300,280),Vector2(150,34),2.6],[Vector2(1165,520),Vector2(40,120),3.4],[Vector2(850,190),Vector2(190,34),3.2]]
# Boulders and old field walls give cover on the open ground.
const TORS=[Vector2(530,395),Vector2(612,500),Vector2(748,415),Vector2(400,500),Vector2(270,560),Vector2(420,745),Vector2(560,560),Vector2(800,455),Vector2(230,700),Vector2(655,715)]
const WALLS=[[Vector2(515,470),.2,15.],[Vector2(620,395),1.1,12.],[Vector2(730,540),-.4,14.],[Vector2(365,350),1.5,12.],[Vector2(875,395),1.45,12.],[Vector2(430,575),.1,13.],[Vector2(560,740),-.1,14.],[Vector2(255,520),.05,14.],[Vector2(800,560),1.4,13.],[Vector2(585,330),.5,11.],[Vector2(190,625),1.2,12.],[Vector2(840,300),-.3,12.]]
const BALES=[Vector2(630,560),Vector2(646,585),Vector2(718,570),Vector2(735,630),Vector2(560,640),Vector2(520,530),Vector2(500,585),Vector2(800,630),Vector2(640,690),Vector2(700,700),Vector2(590,530),Vector2(470,500),Vector2(360,590),Vector2(330,640),Vector2(780,690),Vector2(410,660)]
const BASES=[Vector2(345,505),Vector2(992,440)]
# The first, third and fifth lie as far from one base as from the other. The
# second and fourth mirror each other.
const HILLS=[Vector2(668,463),Vector2(835,460),Vector2(690,560),Vector2(500,490),Vector2(652,365)]
# Where water comes over the edge, as a share of the way around it.
const FALLS=[.085,.60,.735,.93]
static var made:Dictionary={}

var radius:float
var unit:float
var ring:=PackedVector2Array()
var normals:=PackedVector2Array()
var offsets:=PackedFloat32Array()
# The finished outline by equal steps, for walking around it.
var walk:=PackedVector2Array()
var girth:float
var corner:float
var bloom:=PackedVector2Array()
# Every stretch of path, from a to b.
var track_a:=PackedVector2Array()
var track_b:=PackedVector2Array()
var woods_a:=PackedVector2Array()
var woods_b:=PackedVector2Array()
var rises:=PackedVector4Array()
var lifts:=PackedFloat32Array()
var clumps:=PackedVector3Array()
# Middle and half size of each building, towers last.
var boxes:=PackedVector4Array()
var towers:=PackedVector2Array()
var yards:=PackedVector4Array()

static func of(size:float)->FieldPlan:
	if !made.has(size):made[size]=FieldPlan.new(size)
	return made[size]

func at(p:Vector2)->Vector2:return (p-MIDDLE)*unit
func places(list:Array)->Array:return list.map(func(p):return at(p))

func _init(size:float)->void:
	radius=size;unit=2.*size/WIDTH
	var line:=PackedVector2Array()
	for p in OUTLINE:line.append(at(p))
	# Shrink the corners, then grow them back round.
	ring=Geometry2D.offset_polygon(Geometry2D.convex_hull(line),-ROUND*unit,Geometry2D.JOIN_MITER)[0]
	if Geometry2D.is_polygon_clockwise(ring):ring.reverse()
	for i in ring.size():
		var way:=(ring[(i+1)%ring.size()]-ring[i]).normalized()
		var out:=Vector2(way.y,-way.x)
		if out.dot(ring[i])<0.:out=-out
		normals.append(out);offsets.append(out.dot(ring[i]))
	var dense:=PackedVector2Array()
	for i in 1440:
		var ray:=Vector2.from_angle(i*TAU/1440.)
		var far:=0.
		var end:=radius*2.
		for j in 24:
			var mid:=(far+end)*.5
			if beyond(ray*mid)<0.:far=mid
			else:end=mid
		dense.append(ray*far)
		corner=maxf(corner,far)
	var spans:=PackedFloat32Array([0.])
	for i in dense.size():spans.append(spans[i]+dense[i].distance_to(dense[(i+1)%dense.size()]))
	girth=spans[-1]
	var k:=0
	for i in 2048:
		var goal:=girth*i/2048.
		while spans[k+1]<goal:k+=1
		walk.append(dense[k].lerp(dense[(k+1)%dense.size()],(goal-spans[k])/(spans[k+1]-spans[k])))
	for p in FLOWERS:bloom.append(at(p))
	for path in PATHS:
		var list:=PackedVector2Array()
		for p in path:list.append(at(p))
		# Cut the corners once so bends read as walked, not drawn.
		var bent:=PackedVector2Array([list[0]])
		for i in range(1,list.size()-1):
			bent.append(list[i].lerp(list[i-1],.24));bent.append(list[i].lerp(list[i+1],.24))
		bent.append(list[-1])
		list=bent
		for i in list.size()-1:track_a.append(list[i]);track_b.append(list[i+1])
	for strip in WOODS:
		for i in strip.size()-1:woods_a.append(at(strip[i]));woods_b.append(at(strip[i+1]))
	for r in RISES:
		var mid:=at(r[0])
		rises.append(Vector4(mid.x,mid.y,r[1].x*unit,r[1].y*unit));lifts.append(r[2]*lerpf(.8,1.25,(radius-128.)/128.))
	for p in PATCHES:
		var mid:=at(Vector2(p.x,p.y))
		clumps.append(Vector3(mid.x,mid.y,p.z*unit))
	for y in YARDS:
		var mid:=at(y[0])
		yards.append(Vector4(mid.x,mid.y,y[1].x*unit,y[1].y*unit))
	for h in HOUSES:
		var mid:=at(h[0])
		# Rooms keep a sensible size on the widest field.
		var half:Vector2=h[1]*minf(unit,.32)*.5
		boxes.append(Vector4(mid.x,mid.y,maxf(half.x,2.35),maxf(half.y,2.2)))
	for t in TOWERS:
		var mid:=at(t)
		towers.append(mid);boxes.append(Vector4(mid.x,mid.y,4.7,4.7))

# The lists are read by many threads at once. Taking each one a single time per
# call keeps the threads from waiting on its reference count.
# Metres outside the edge of the field, negative inside.
func beyond(p:Vector2)->float:
	var most:=-INF
	var face:=normals
	var far:=offsets
	for i in face.size():most=maxf(most,face[i].dot(p)-far[i])
	if most>0.:
		most=INF
		var line:=ring
		var last:=line[-1]
		for q in line:
			most=minf(most,p.distance_squared_to(onto(p,last,q)))
			last=q
		most=sqrt(most)
	return most-ROUND*unit

func nearest(p:Vector2)->Vector2:
	var best:=p
	var gap:=INF
	var line:=ring
	for i in line.size():
		var q:=onto(p,line[i],line[(i+1)%line.size()])
		var d:=p.distance_squared_to(q)
		if d<gap:gap=d;best=q
	return best

# Keep a point inside the field.
func within(p:Vector2)->Vector2:
	if beyond(p)<=0.:return p
	var root:=nearest(p)
	return root+(p-root).normalized()*(ROUND*unit)

# The edge, by the same angle all round that a circle would use.
func rim(a:float)->Vector2:
	var way:=walk
	var f:=fposmod(a/TAU,1.)*way.size()
	var i:=mini(int(f),way.size()-1)
	return way[i].lerp(way[(i+1)%way.size()],f-i)
func outward(a:float)->Vector2:
	var p:=rim(a)
	return (p-nearest(p)).normalized()

# The engine has a helper for this, but threads queue up to use it.
static func onto(p:Vector2,a:Vector2,b:Vector2)->Vector2:
	var n:=b-a
	return a+n*clampf(n.dot(p-a)/maxf(n.length_squared(),1e-12),0.,1.)
static func to_line(p:Vector2,a:Vector2,b:Vector2)->float:
	return p.distance_to(onto(p,a,b))

func trail(p:Vector2)->float:
	# Bend the straight runs so they read as worn tracks.
	var q:=p+Vector2(1.5*sin(p.y*.071)+.5*sin(p.y*.19),1.6*sin(p.x*.063+1.)+.5*sin(p.x*.17))
	var best:=INF
	var from:=track_a
	var to:=track_b
	for i in from.size():
		var a:=from[i]
		var n:=to[i]-a
		best=minf(best,q.distance_squared_to(a+n*clampf(n.dot(q-a)/n.length_squared(),0.,1.)))
	return sqrt(best)

# Metres to the nearest wall, zero or less inside.
func hut(p:Vector2)->float:
	var best:=INF
	var list:=boxes
	for b in list:
		var x:=absf(p.x-b.x)-b.z
		var y:=absf(p.y-b.y)-b.w
		best=minf(best,Vector2(maxf(x,0.),maxf(y,0.)).length()+minf(maxf(x,y),0.))
	return best

# One in the middle of the flowers, zero outside them.
func flowers(p:Vector2)->float:
	var gap:=INF
	var line:=bloom
	for i in line.size():gap=minf(gap,to_line(p,line[i],line[(i+1)%line.size()]))
	if !Geometry2D.is_point_in_polygon(p,line):gap=-gap
	return smoothstep(-1.2,2.6,gap+1.3*sin(p.x*.23)*cos(p.y*.19))

# How likely a tree is to stand: dense woods, patches, and a few in the open.
func trees(p:Vector2)->float:
	var ragged:=2.6*sin(p.x*.11+.7)*cos(p.y*.13)+1.3*sin(p.x*.31-p.y*.27)
	var best:=INF
	var from:=woods_a
	var to:=woods_b
	for i in from.size():best=minf(best,to_line(p,from[i],to[i])-WOODS_REACH*unit)
	# The strip between the woods and the cliffs is wooded as well.
	var d:=beyond(p)
	if d<=0. and best<-d+10.:best=minf(best,maxf(best-8.,-6.)) if d>-14. else best
	var dense:=1.-smoothstep(-3.,3.5,best+ragged)
	var patch:=0.
	var groups:=clumps
	for c in groups:patch=maxf(patch,1.-smoothstep(c.z-3.,c.z+2.5,p.distance_to(Vector2(c.x,c.y))+ragged*.6))
	return maxf(maxf(dense,patch*.42),.011)

func ground(p:Vector2)->float:
	var h:=1.15*sin(p.x*.031+p.y*.017+.6)+.95*cos(p.y*.047-p.x*.012)+.40*sin(p.x*.083+p.y*.061)+.13*sin(p.x*.248-p.y*.18)
	var hills:=rises
	var tall:=lifts
	for i in hills.size():
		var r:=hills[i]
		var q:=Vector2((p.x-r.x)/r.z,(p.y-r.y)/r.w)
		var e:=q.length_squared()
		if e<7.:h+=tall[i]*exp(-e)
	return h
# Level yards run smoothly into the slopes around them.
func levelled(p:Vector2,h:float)->float:
	var level:=yards
	for y in level:
		var x:=absf(p.x-y.x)-y.z
		var z:=absf(p.y-y.y)-y.w
		var gap:=Vector2(maxf(x,0.),maxf(z,0.)).length()
		if gap<14.:h=lerpf(.6+.10*sin(p.x*.2)*cos(p.y*.17),h,smoothstep(1.,14.,gap))
	return h
