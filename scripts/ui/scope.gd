class_name ScopeSight
extends RefCounted
# The picture through the rifle scope. The reticle lies in the first focal plane:
# its marks are true mils at every magnification and in any window, so what they
# measure can be used to hold for drop and wind. Drawn on the display's canvas.
const Look=preload("res://scripts/ui/look.gd")
const Shots=preload("res://scripts/combat/flight.gd")
const Air=preload("res://scripts/combat/wind.gd")
const INK=Color("0c0e0c")
# Mark spacing and numbered spacing in mils, finest first.
const STEPS=[[.5,2.],[1.,5.],[2.,10.],[5.,20.],[10.,50.]]
var game
# Where the eye sits behind the glass, in shares of the picture radius.
var eye:=Vector2.ZERO
var last:=Vector2.ZERO
var dialled:=0
var dial_time:=0.
static var shadow:GradientTexture2D=make_shadow()

static func make_shadow()->GradientTexture2D:
	var t:=GradientTexture2D.new();var g:=Gradient.new()
	g.offsets=PackedFloat32Array([0.,.78,.9,1.])
	g.colors=PackedColorArray([Color(0,0,0,0),Color(0,0,0,0),Color(.002,.003,.003,.42),Color(.002,.003,.003,.985)])
	t.gradient=g;t.fill=GradientTexture2D.FILL_RADIAL;t.fill_from=Vector2(.5,.5);t.fill_to=Vector2(.5+.5/SPREAD,.5)
	t.width=512;t.height=512
	return t
const SPREAD=1.4

# Pixels to a mil for a view this wide with this horizontal field of view.
static func mil(width:float,fov:float)->float:
	return width*.5*tan(.001)/tan(deg_to_rad(fov)*.5)
static func steps(px:float,k:float)->Array:
	for pair in STEPS:
		if pair[0]*px>=5.*k:return pair
	return STEPS.back()

func settle(dt:float)->void:
	var now:=Vector2(game.cam.rotation.y,game.cam.rotation.x)
	var turn:Vector2=Vector2(angle_difference(last.x,now.x),now.y-last.y)*game.cam.power/maxf(.001,dt)
	last=now
	var p=game.session.me()
	var push:=Vector2(turn.x,turn.y).limit_length(9.)*.016
	push.y+=clampf(game.cam.kick*2.6,0.,.2)
	if p:push+=Vector2(sin(game.cam.gait),absf(cos(game.cam.gait)))*.035*game.cam.gait_gain
	eye=eye.lerp(push.limit_length(.22),1.-exp(-dt*(9. if push.length()>eye.length() else 5.)))
	dial_time-=dt
	if p and p.zero!=dialled:
		if dialled>0:dial_time=1.6
		dialled=p.zero

func draw(on,p,center:Vector2,k:float)->void:
	settle(minf(.05,on.get_process_delta_time()))
	if p.glass:return
	var rad:=minf(on.size.x,on.size.y)*.46
	var outside:float=on.size.length()
	on.draw_arc(center,rad+outside*.5-1.,0,TAU,160,Color(.004,.005,.005),outside,true)
	var half:=Vector2.ONE*rad*SPREAD
	on.draw_texture_rect(shadow,Rect2(center+Vector2(eye.x,eye.y)*rad-half,half*2.),false)
	on.draw_arc(center,rad-1.,0,TAU,160,Color(0,0,0,.9),4.*k,true)
	on.draw_arc(center,rad+1.6*k,PI*1.08,PI*1.92,90,Color(.55,.6,.62,.16),1.4*k,true)
	reticle(on,center,rad,k)
	facts(on,p,center,rad,k)

func reticle(on,c:Vector2,rad:float,k:float)->void:
	var px:=mil(on.size.x,game.cam.fov)
	var fine:=1.25*maxf(1.,on.size.y/1080.)
	var pair:=steps(px,k)
	var minor:float=pair[0]
	var major:float=pair[1]
	var gap:=maxf(4.*k,px*.35)
	var post:=rad*.68
	for side in [Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT,Vector2.UP]:
		on.draw_line(c+side*gap,c+side*post,INK,fine,true)
		on.draw_line(c+side*post,c+side*rad*.985,INK,maxf(4.*k,fine*3.4),true)
		var across:Vector2=side.orthogonal()
		var n:=1
		while n*minor*px<post-3.:
			var at:float=n*minor
			var q:Vector2=c+side*at*px
			var big:=is_zero_approx(fposmod(at+.0001,major)-.0001)
			var wide:=(6.5 if big else 3.2)*k
			on.draw_line(q-across*wide,q+across*wide,INK,fine,true)
			if big and side!=Vector2.UP and at*px>18.*k:
				var where:Vector2=q+(Vector2(0.,19.*k) if side.x!=0. else Vector2(-11.*k,5.*k))
				on.draw_string(Look.HEAD,(where-Vector2(Look.HEAD.get_string_size(str(int(at)),HORIZONTAL_ALIGNMENT_LEFT,-1,int(13*k)).x*(.5 if side.x!=0. else 1.),0.)).round(),str(int(at)),HORIZONTAL_ALIGNMENT_LEFT,-1,int(13*k),Color(INK,.9))
			n+=1
	# Rows of dots below the middle, to hold off for wind and drop together.
	var row:=1
	while row<=5:
		var y:=row*major*px
		if y>post-6.*k:break
		for i in range(1,row+4):
			var x:=i*minor*2.*px
			if x<26.*k:continue
			if Vector2(x,y).length()>rad*.66:break
			for s in [-1.,1.]:on.draw_circle(c+Vector2(x*s,y),1.35*k,Color(INK,.92),true,-1.,true)
		row+=1
	on.draw_circle(c,1.7*k,Look.RED,true,-1.,true)

func facts(on,p,c:Vector2,rad:float,k:float)->void:
	var corner:=c+Vector2(.77,.72)*rad
	var warm:=dial_time>0.
	on.ink(corner,"ZERO %d"%p.zero,int((22 if warm else 18)*k),Look.ACCENT if warm else Look.TEXT,Look.small_digits)
	on.ink(corner+Vector2(0,24*k),"%d×"%game.magnification(),int(20*k),Look.TEXT,Look.small_digits)
	var seen:Dictionary=game.glass.reading
	if !seen.is_empty():
		var a:=clampf((game.glass.KEEP-seen.age)*.5,0.,1.)
		var hold:=Shots.hold(p.gun,game.session.rules,p.zero,seen.metres,p.build)
		on.ink(corner-Vector2(0,48*k),"RANGE %d m"%roundi(seen.metres),int(17*k),Color(Look.TEXT,a),Look.small_digits)
		on.ink(corner-Vector2(0,26*k),"HOLD %s%.1f"%["+" if hold>=0. else "−",absf(hold)],int(17*k),Color(Look.ACCENT,a),Look.small_digits)
	breeze(on,c+Vector2(.84,-.76)*rad,k)
	if p.steady or p.breath<1 or p.brace>.4:
		var low:=c+Vector2(0,rad*.86)
		on.bar(low-Vector2(70*k,0),140*k,maxf(0.,p.breath),Look.TEXT if p.breath>.25 else Look.WARN,2.)
		var word:="STEADY" if p.steady else "OUT OF BREATH" if p.breath<0. else "RESTED" if p.brace>.4 else ""
		if word:on.ink(low-Vector2(0,9*k),word,int(14*k),Look.WARN if p.breath<0. else Look.TEXT,Look.HEAD,HORIZONTAL_ALIGNMENT_CENTER)
		if p.steady and p.brace>.4:on.ink(low+Vector2(0,18*k),"RESTED",int(13*k),Look.DIM,Look.HEAD,HORIZONTAL_ALIGNMENT_CENTER)

# Which way the air moves across the view, in three rough strengths. The exact
# figure is on the binoculars.
func breeze(on,at:Vector2,k:float,numbers:bool=false)->void:
	var gust:Vector3=Air.now
	if int(game.session.rules.get("wind",1))==0:return
	var flow:=gust.rotated(Vector3.UP,-game.cam.rotation.y)
	var way:=Vector2(flow.x,flow.z).normalized()
	var n:=1 if gust.length()<1.6 else 2 if gust.length()<4. else 3
	for i in n:
		var tip:=at+way*(i*8.-(n-1)*4.+4.)*k
		var side:=way.orthogonal()*6.*k
		for pass_ in 2:
			var o:=Vector2(1,1) if pass_==0 else Vector2.ZERO
			on.draw_polyline(PackedVector2Array([tip-way*6.*k+side+o,tip+o,tip-way*6.*k-side+o]),Color(0,0,0,.6) if pass_==0 else Look.TEXT,2.2*k,true)
	var words:="WIND" if !numbers else "%.1f m/s"%gust.length()
	on.ink(at+Vector2(0,30*k),words,int((13 if !numbers else 17)*k),Look.TEXT,Look.small_digits,HORIZONTAL_ALIGNMENT_CENTER)
