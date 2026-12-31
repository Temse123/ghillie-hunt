extends RefCounted
# Buildings of Map#4: timber houses, a large two-storey hall marked H, farm
# barns, hay bales and four tall towers with ramps up to a sniping deck.
# Everything solid is a plain box, so shots stop where the boards are drawn.
const F=preload("res://scripts/world/forge.gd")
const TOWER_HIGH=26.
const FLIGHTS=8
const ROOF=Color("4b4039")
const TIMBER=Color("6a563f")
const PALETTE=[Color("a58a66"),Color("b3a285"),Color("96674d"),Color("9d9886"),Color("aa7b58")]
var land
var f
var frame:Transform3D
var dice:=RandomNumberGenerator.new()

func build(valley)->void:
	land=valley;dice.seed=4410
	var plan:FieldPlan=land.plan
	for i in plan.boxes.size():
		var b:=plan.boxes[i]
		var mid:=Vector2(b.x,b.y)
		land.landmarks.append(mid)
		f=F.new()
		if i>=FieldPlan.HOUSES.size():tower(mid)
		elif i==0:hall(mid,b.z*2.,b.w*2.)
		else:house(mid,b.z*2.,b.w*2.,i>=FieldPlan.FARM)
		if land.visual:
			var node:=F.instance(land.base,f.bake(F.siding()),frame.origin)
			node.basis=frame.basis
			node.gi_mode=GeometryInstance3D.GI_MODE_STATIC
	bales()

func place(mid:Vector2,turn:float=0.)->void:
	frame=Transform3D(Basis(Vector3.UP,turn),Vector3(mid.x,land.floor_at(mid.x,mid.y),mid.y))
func see(at:Vector3,size:Vector3,color:Color,tilt:Basis=Basis.IDENTITY)->void:
	if land.visual:f.add("box",at,size,color,tilt)
func block(at:Vector3,size:Vector3,tilt:Basis=Basis.IDENTITY)->void:
	var box:=BoxShape3D.new();box.size=size
	land.solid(box,frame*Transform3D(tilt,at))
func board(at:Vector3,size:Vector3,color:Color,tilt:Basis=Basis.IDENTITY)->void:
	see(at,size,color,tilt);block(at,size,tilt)

# A wall from a to b with real openings: [middle along the wall, width, sill, top].
func wall(a:Vector2,b:Vector2,low:float,high:float,holes:Array,color:Color)->void:
	var long:=a.distance_to(b)
	var way:=(b-a)/long
	var out:=Vector2(way.y,-way.x)
	var tilt:=Basis(Vector3.UP,-way.angle())
	var from:=0.
	var pieces:Array=[]
	for h in holes+[[long+1.,0.,0.,0.]]:
		var left:float=minf(long,h[0]-h[1]*.5)
		if left-from>.02:pieces.append([from,left,low,high])
		if h[1]>0.:
			var right:float=h[0]+h[1]*.5
			if h[2]>low+.02:pieces.append([left,right,low,h[2]])
			if high-h[3]>.02:pieces.append([left,right,h[3],high])
			from=right
			for x in [left,right]:
				var p:Vector2=a+way*x
				see(Vector3(p.x,(h[2]+h[3])*.5,p.y),Vector3(.13,h[3]-h[2]+.12,.30),TIMBER.darkened(.25),tilt)
			var mid:Vector2=a+way*h[0]
			for y in [h[2],h[3]]:
				if y>low+.05:see(Vector3(mid.x,y,mid.y),Vector3(h[1]+.26,.11,.34),TIMBER.darkened(.25),tilt)
	for p in pieces:
		var c:Vector2=a+way*(p[0]+p[1])*.5
		board(Vector3(c.x,(p[2]+p[3])*.5,c.y),Vector3(p[1]-p[0],p[3]-p[2],.20),color,tilt)
		# Upright boards of slightly different tone over the plain wall.
		var n:=maxi(1,roundi((p[1]-p[0])/.34))
		var step:float=(p[1]-p[0])/n
		for i in n:
			var q:Vector2=a+way*(p[0]+(i+.5)*step)+out*.115
			see(Vector3(q.x,(p[2]+p[3])*.5,q.y),Vector3(step-.035,p[3]-p[2]-.01,.05),color.darkened(dice.randf()*.26),tilt)

# Two sloping roof panels along the longer side, with closed ends.
func gable(w:float,d:float,high:float,color:Color)->void:
	var along:=w>=d
	var span:=d if along else w
	var long:=(w if along else d)+.8
	var turn:=Basis.IDENTITY if along else Basis(Vector3.UP,PI*.5)
	var peak:=span*.36
	var slope:=atan2(peak,span*.5)
	var length:=(span*.5+.42)/cos(slope)
	for side in [-1.,1.]:
		var tilt:Basis=turn*Basis(Vector3.RIGHT,side*slope)
		var mid:Vector3=turn*Vector3(0.,high+peak-.5*(span*.5+.42)*tan(slope)+.10,side*.5*(span*.5+.42))
		board(mid,Vector3(long,.14,length),color,tilt)
		if !land.visual:continue
		var rows:=int(length/.30)
		for i in rows:
			see(mid+tilt*Vector3(0.,.075+.012*(i%2),(i+.5)*length/rows-length*.5),Vector3(long+.04,.045,length/rows-.02),color.darkened(dice.randf()*.24),tilt)
	see(Vector3(0.,high+peak+.20,0.),Vector3(long+.06 if along else .26,.12,.26 if along else long+.06),color.darkened(.2))
	for end in [-1.,1.]:
		var x:float=end*((w if along else d)*.5)
		var tri:=PackedVector3Array()
		for t in [-.10,.10]:
			for q in [Vector2(-span*.5,high),Vector2(span*.5,high),Vector2(0.,high+peak)]:tri.append(turn*Vector3(x+t,q.y,q.x))
		var prism:=ConvexPolygonShape3D.new();prism.points=tri
		land.solid(prism,frame)
		if !land.visual:continue
		var n:=int(span/.34)
		for i in n:
			var z:=(i+.5)*span/n-span*.5
			var tall:=peak*(1.-absf(z)/(span*.5))
			see(turn*Vector3(x+end*.02,high+tall*.5,z),Vector3(.16,tall+.02,span/n+.01),color.lightened(.16).darkened(dice.randf()*.22),turn)

func house(mid:Vector2,w:float,d:float,farm:bool)->void:
	place(mid)
	var color:Color=Color("a4503c") if farm else PALETTE[dice.randi()%PALETTE.size()]
	var high:=3.5 if farm else 2.75
	var door:=2.3 if farm else 1.35
	var top:=2.7 if farm else 2.15
	var x:=w*.5-.1
	var z:=d*.5-.1
	var shift:=(w*.5-door*.5-.7)*dice.randf_range(-.8,.8)
	var pane:=[.95,1.85]
	# Doors on opposite sides, so nobody is trapped inside.
	var front:Array=[[w*.5-.1+shift,door,0.,top]]
	var back:Array=[[w*.5-.1+shift*.6,door,0.,top]]
	if w>6.4:
		for row in [front,back]:
			var at:float=row[0][0]
			var free:float=at*.5-door*.25 if at>w*.5 else at+door*.5+(w-.2-at-door*.5)*.5
			if at>w*.5:row.push_front([free,1.1,pane[0],pane[1]])
			else:row.append([free,1.1,pane[0],pane[1]])
	wall(Vector2(-x,z),Vector2(x,z),-.5,high,front,color)
	wall(Vector2(x,-z),Vector2(-x,-z),-.5,high,back.map(func(v):return [w-.2-v[0],v[1],v[2],v[3]]) if back.size()==1 else [[w-.2-back[1][0],back[1][1],back[1][2],back[1][3]],[w-.2-back[0][0],back[0][1],back[0][2],back[0][3]]],color)
	for side in [-1.,1.]:
		var a:=Vector2(side*x,side*z)
		var b:=Vector2(side*x,-side*z)
		wall(a,b,-.5,high,[[z,1.15,pane[0],pane[1]]],color)
	for sx in [-1.,1.]:
		for sz in [-1.,1.]:see(Vector3(sx*x,high*.5-.2,sz*z),Vector3(.30,high+.5,.30),TIMBER.darkened(.3))
	f.finish=F.SHELTERED
	board(Vector3(0.,-.17,0.),Vector3(w-.3,.44,d-.3),Color("8a745a"))
	if land.visual:
		var n:=int((d-.3)/.28)
		for i in n:see(Vector3(0.,.055,(i+.5)*(d-.3)/n-(d-.3)*.5),Vector3(w-.32,.02,(d-.3)/n-.02),Color("9a8263").darkened(dice.randf()*.25))
	# Low ramps over the sill, so nobody catches a foot on it.
	for side in [-1.,1.]:
		var at:float=front[0][0] if side>0. else back[0][0]
		if w>6.4:
			for h in (front if side>0. else back):
				if h[2]<.1:at=h[0]
		land.doors.append([frame*Vector3(at-x,.1,side*(z-1.2)),frame*Vector3(at-x,0.,side*(z+2.2))])
		board(Vector3(at-x,-.045,side*(z+.42)),Vector3(door-.1,.12,.95),Color("6d6a62"),Basis(Vector3.RIGHT,side*.10))
	f.finish=1.
	gable(w,d,high,ROOF if !farm else Color("55504a"))
	f.finish=F.SHELTERED
	if farm:
		for p in [Vector3(-x+.8,.65,-z+.8),Vector3(x-.8,.65,z-.8)]:board(p,Vector3(1.1,1.2,1.1),Color("a08a4c"),Basis(Vector3.UP,.1))
	else:
		var corner:=Vector3(-signf(shift+.01)*(x-.55),0.,-z+.55)
		board(corner+Vector3.UP*.45,Vector3(.8,.8,.8),Color("77634a"),Basis(Vector3.UP,.15))
		f.finish=1.
		if dice.randf()<.7:
			var up:=high+minf(w,d)*.36
			board(Vector3(w*.24,up-.1,-d*.12),Vector3(.62,1.7,.62),Color("6f655c"))
			see(Vector3(w*.24,up+.78,-d*.12),Vector3(.76,.12,.76),Color("5a524b"))

# Two storeys, windows on every side, stairs along the back and an H on the roof.
func hall(mid:Vector2,w:float,d:float)->void:
	place(mid)
	var color:=Color("c6bfac")
	var x:=w*.5-.1
	var z:=d*.5-.1
	var story:=3.1
	var high:=story*2.+.15
	for level in 2:
		var low:=story*level
		var bottom:=-.5 if level==0 else low
		var roofline:=low+story if level==0 else high
		var sill:=low+.95
		var head:=low+1.95
		for side in 4:
			var long:=(w if side%2==0 else d)-.2
			var a:Vector2=[Vector2(-x,z),Vector2(x,z),Vector2(x,-z),Vector2(-x,-z)][side]
			var b:Vector2=[Vector2(x,z),Vector2(x,-z),Vector2(-x,-z),Vector2(-x,z)][side]
			var holes:=[]
			if side==0 and level==0:holes=[[long*.2,1.2,sill,head],[long*.5,1.9,0.,2.35],[long*.8,1.2,sill,head]]
			elif side==1 and level==0:holes=[[long*.32,1.5,0.,2.25],[long*.70,1.2,sill,head]]
			elif side==3 and level==0:holes=[[long*.5,1.2,sill,head]]
			elif side==2 and level==0:holes=[[long*.12,1.3,0.,2.2]]
			else:holes=[[long*.22,1.2,sill,head],[long*.5,1.2,sill,head],[long*.78,1.2,sill,head]]
			wall(a,b,bottom,roofline,holes,color)
	for sx in [-1.,1.]:
		for sz in [-1.,1.]:see(Vector3(sx*x,high*.5-.2,sz*z),Vector3(.36,high+.6,.36),Color("6b655a"))
	f.finish=F.SHELTERED
	board(Vector3(0.,-.17,0.),Vector3(w-.3,.44,d-.3),Color("8d8069"))
	for p in [[Vector3(0.,0.,z-1.2),Vector3(0.,0.,z+2.2)],[Vector3(x-1.2,0.,z-(d-.2)*.32),Vector3(x+2.2,0.,z-(d-.2)*.32)],[Vector3(x-(w-.2)*.12,0.,-z+1.2),Vector3(x-(w-.2)*.12,0.,-z-2.2)]]:
		land.doors.append([frame*p[0],frame*p[1]])
	for p in [[Vector3(0.,-.045,z+.45),0.,1.8],[Vector3(x+.45,-.045,z-(d-.2)*.32),PI*.5,1.4],[Vector3(x-(w-.2)*.12,-.045,-z-.45),PI,1.2]]:
		board(p[0],Vector3(p[2],.12,1.),Color("6d6a62"),Basis(Vector3.UP,p[1])*Basis(Vector3.RIGHT,.10))
	# The stair rises along the back wall toward the left.
	var wide:=1.35
	var run:=minf(5.7,w-4.2)
	var top_x:=-x+1.35
	var stair_z:=-z+.12+wide*.5
	var slope:=atan2(story,run)
	var tilt:=Basis(Vector3.BACK,-slope)
	board(Vector3(top_x+run*.5,story*.5-.02,stair_z)-tilt.y*.09,Vector3(run/cos(slope)+.02,.18,wide),Color("67563f"),tilt)
	if land.visual:
		for i in 14:see(Vector3(top_x+run*(i+.5)/14.,story*(1.-(i+.5)/14.)-.03,stair_z),Vector3(run/14.,.12,wide-.04),Color("77654b").darkened(.1*(i%2)))
	land.climbs.append([frame*Vector3(top_x+run+.8,.1,stair_z),frame*Vector3(top_x-.5,story,stair_z),frame*Vector3(-x+1.,story,z-1.)])
	var back:=-z+.12+wide
	board(Vector3(0.,story-.09,(back+z)*.5),Vector3(w-.3,.18,z-back),Color("94805f"))
	board(Vector3((-x+top_x)*.5,story-.09,stair_z),Vector3(top_x+x,.18,wide),Color("94805f"))
	var edge:=top_x+run
	if x-edge>.1:board(Vector3((edge+x)*.5,story-.09,stair_z),Vector3(x-edge,.18,wide),Color("94805f"))
	board(Vector3((top_x+.15+edge)*.5,story+.5,back+.04),Vector3(edge-top_x-.15,1.,.08),TIMBER)
	board(Vector3(edge+.04,story+.5,stair_z),Vector3(.08,1.,wide),TIMBER)
	# Shelter inside from the windows opposite.
	board(Vector3(w*.18,.55,z*.25),Vector3(1.7,1.,.8),Color("77634a"),Basis(Vector3.UP,.3))
	board(Vector3(w*.2,story+.5,z*.2),Vector3(1.5,1.,.8),Color("77634a"),Basis(Vector3.UP,-.4))
	f.finish=1.
	board(Vector3(0.,high+.1,0.),Vector3(w+.7,.24,d+.7),Color("57524b"))
	for side in 4:
		var turn:=Basis(Vector3.UP,side*PI*.5)
		var reach:=(d if side%2==0 else w)*.5+.27
		see(turn*Vector3(0.,high+.32,reach),Vector3((w if side%2==0 else d)+.7,.34,.16),Color("6b655a"),turn)
	for at in [Vector3(0.,high+.24,0.)]:
		see(at,Vector3(4.9,.02,4.9),Color("8d8878"))
		# The mark on the roof is kept clear of snow.
		f.finish=F.SHELTERED
		for sx in [-1.,1.]:see(at+Vector3(sx*1.05,.02,0.),Vector3(.62,.03,3.3),Color("d8412c"))
		see(at+Vector3(0.,.02,0.),Vector3(1.6,.03,.62),Color("d8412c"))
	for sx in [-1.,1.]:see(Vector3(sx*.42,2.88,z+.16),Vector3(.2,.86,.07),Color("d8412c"))
	see(Vector3(0.,2.88,z+.16),Vector3(.7,.2,.07),Color("d8412c"))

# Ramps wind up between inner and outer posts to a deck with a chest-high wall.
func tower(mid:Vector2)->void:
	place(mid,roundf(atan2(-mid.x,-mid.y)/(PI*.5))*PI*.5)
	var reach:=3.7
	var wide:=1.7
	var inner:=reach-wide*.5
	var outer:=reach+wide*.5
	var rise:=TOWER_HIGH/FLIGHTS
	var run:=inner*2.
	var slope:=atan2(rise,run)
	var plank:=Color("77634a")
	for sx in [-1.,1.]:
		for sz in [-1.,1.]:
			var post:=BoxShape3D.new();post.size=Vector3(.30,TOWER_HIGH+3.4,.30)
			for r in [inner-.16,outer+.10]:
				var tall:=TOWER_HIGH+.6 if r<outer else TOWER_HIGH+3.4
				block(Vector3(sx*r,tall*.5-.6,sz*r),Vector3(.30,tall,.30))
				see(Vector3(sx*r,tall*.5-.6,sz*r),Vector3(.30,tall,.30),TIMBER.darkened(dice.randf()*.2))
	if land.visual:
		for j in 6:
			var lo:=.4+j*4.2
			var hi:=lo+4.2
			for k in 4:
				var turn:=Basis(Vector3.UP,k*PI*.5)
				var a:=inner-.2
				f.rod(turn*Vector3(-a,lo,a),turn*Vector3(a,hi,a),.13,TIMBER.darkened(.1))
				f.rod(turn*Vector3(a,lo,a),turn*Vector3(-a,hi,a),.13,TIMBER.darkened(.18))
				f.rod(turn*Vector3(-a,hi,a),turn*Vector3(a,hi,a),.16,TIMBER)
	var steps:=[frame*Vector3(-reach-.6,.1,reach)]
	for i in FLIGHTS:
		var turn:=Basis(Vector3.UP,i*PI*.5)
		var low:=i*rise
		var tilt:=turn*Basis(Vector3.BACK,slope)
		var length:=run/cos(slope)
		var mid_at:=turn*Vector3(0.,low+rise*.5,reach)
		board(mid_at-tilt.y*.08,Vector3(length+.04,.16,wide),plank.darkened(.12),tilt)
		if i==0:block(mid_at-tilt.y*.4-tilt.x*(length*.5+.1),Vector3(1.4,.8,wide),tilt)
		var landing:=turn*Vector3(reach,low+rise,reach)
		steps.append(frame*landing)
		board(landing-Vector3.UP*.08,Vector3(wide,.16,wide),plank.darkened(.05))
		if land.visual:
			for j in 11:see(mid_at+tilt*Vector3((j-5)*length/11.,.02,0.),Vector3(.09,.05,wide-.05),plank.lightened(.1),tilt)
			f.rod(turn*Vector3(outer,low+rise-.1,outer),turn*Vector3(inner,low+rise-1.5,inner),.13,TIMBER)
		# Boards on both sides of the climb: low cover, and no stepping off by accident.
		for side in [inner+.05,outer-.05]:
			board(turn*Vector3(0.,low+rise*.5+.52,side),Vector3(length,.82,.07),plank.darkened(.2+dice.randf()*.1),tilt)
		if i<FLIGHTS-1:
			board(landing+turn*Vector3(wide*.5-.05,.52,0.),Vector3(.07,.9,wide),plank.darkened(.25),turn)
			board(landing+turn*Vector3(0.,.52,wide*.5-.05),Vector3(wide,.9,.07),plank.darkened(.2),turn)
	steps.append(frame*(Basis(Vector3.UP,(FLIGHTS-1)*PI*.5)*Vector3(reach,TOWER_HIGH,0.)))
	steps.append(frame*Vector3(0.,TOWER_HIGH,0.))
	land.climbs.append(steps)
	f.finish=F.SHELTERED
	# The deck covers everything but the strip over the last ramp.
	var top:=TOWER_HIGH
	var last:=Basis(Vector3.UP,(FLIGHTS-1)*PI*.5)
	board(last*Vector3(0.,top-.09,(inner-outer)*.5),Vector3(outer*2.,.18,inner+outer),plank.darkened(.1),last)
	if land.visual:
		for j in 20:see(last*Vector3(0.,top+.01,-outer+(j+.5)*(inner+outer)/20.),Vector3(outer*2.,.02,(inner+outer)/20.-.03),plank.darkened(dice.randf()*.25),last)
	for k in 4:
		var turn:=Basis(Vector3.UP,k*PI*.5)
		board(turn*Vector3(0.,top+.46,outer-.02),Vector3(outer*2.+.3,.92,.12),plank.darkened(.16),turn)
		see(turn*Vector3(0.,top+.95,outer-.02),Vector3(outer*2.+.36,.07,.26),TIMBER,turn)
		if land.visual:f.rod(turn*Vector3(-outer,top+2.72,outer),turn*Vector3(outer,top+2.72,outer),.2,TIMBER.darkened(.1))
	board(last*Vector3(-.1,top+.46,inner),Vector3(inner*2.-.2,.92,.10),plank.darkened(.2),last)
	for k in 4:
		var turn:=Basis(Vector3.UP,k*PI*.5)
		var pitch:=.42
		f.finish=1.
		var half:=outer+.55
		if land.visual:
			for j in 9:
				var z:=(j+.5)*half/9.
				see(turn*Vector3(0.,top+2.8+(half-z)*tan(pitch),z),Vector3(z*2.+.3,.09,half/9./cos(pitch)+.05),Color("553c33").darkened(dice.randf()*.2),turn*Basis(Vector3.RIGHT,pitch))
	block(Vector3(0.,top+3.4,0.),Vector3(outer*2.+.6,.9,outer*2.+.6))

func bales()->void:
	var straw:=F.new()
	var plan:FieldPlan=land.plan
	var list:=[]
	if land.visual:
		var rows:=[]
		for q in [[-.62,.0],[-.60,.62],[-.52,.76],[.52,.76],[.60,.62],[.62,.0]]:rows.append(Vector2(-q[0],maxf(q[1],.02)))
		straw.finish=.9
		straw.lathe(rows,Vector2.ZERO,Color("c0a25a"),22,11,.02,.55,-.55)
	for p in FieldPlan.BALES:
		var mid:=plan.at(p)
		if land.trail(mid.x,mid.y)<2.4 or land.near_hut(mid,5.):continue
		var turn:=Basis(Vector3.UP,dice.randf()*TAU)
		var at:=Vector3(mid.x,land.floor_at(mid.x,mid.y)+.66,mid.y)
		var drum:=CylinderShape3D.new();drum.radius=.75;drum.height=1.22
		land.solid(drum,Transform3D(turn*Basis(Vector3.RIGHT,PI*.5),at))
		list.append(Transform3D(turn,at))
		var key:=Vector2i(floori(mid.x/8),floori(mid.y/8))
		if !land.cells.has(key):land.cells[key]=[]
		land.cells[key].append(Vector3(mid.x,.9,mid.y))
	if land.visual:land.vegetation.append(F.group(land.trees,straw.bake(F.siding()),list))
