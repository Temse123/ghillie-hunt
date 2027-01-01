class_name FieldHUD
extends Control
const R=preload("res://resources/rules.gd")
const K=preload("res://resources/kit.gd")
const Look=preload("res://scripts/ui/look.gd")
const RadarView=preload("res://scripts/ui/radar.gd")
const WHITE=Look.TEXT
# Secondary text over the world needs more light than it does in a menu.
const SOFT=Color("d2d8d3")
const EDGE=30.
const FEED_LIFE=5.5
var game
var radar=RadarView.new()
var caption:String=""
var note_time:float=0
var ping_time:float=0
var ping_tag:bool=false
var score_visible:bool=false
var wheel:bool=false
var hovered:int=-1
var ease:float=0
var perf_frames:Array=[]
var fps_avg:float=0
var count:int=0
var cpu:float=0
var gpu:float=0
var palette:Array=[WHITE,Color("ffcb62"),Color("c9ff47"),Color("ff658c")]
# Recent tags, newest last: who, whom, colours, rifle, age and whether it is mine.
var feed:Array=[]
var tag_time:float=0
var tag_name:String=""
var tag_detail:String=""
var fallen_by:String=""
var fallen_detail:String=""
var fallen_far:int=0
# What showed you most at the moment you were hit.
var fallen_why:String=""
var hush:float=0
var steel_time:float=0
var steel_far:int=0

func setup(g)->void:
	game=g;mouse_filter=MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(radar)
	add_child(preload("res://scripts/ui/field_notes.gd").new().setup(g))
	radar.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(),true)

func say(msg:String,time:float=2.6)->void:
	caption=msg;note_time=time
func clear()->void:
	feed.clear();tag_time=0;note_time=0;steel_time=0;fallen_by="";fallen_detail="";fallen_far=0;fallen_why=""

func steel(metres:float)->void:
	steel_time=1.7;steel_far=roundi(metres)
	ping_time=.21;ping_tag=false
# The range goes only to the hunter who made the shot. Nobody else learns it.
func record(shooter,q,me)->void:
	var mode:int=game.session.rules.mode
	feed.append({"a":shooter.callsign if shooter else "","b":q.callsign,"ca":R.COLORS[shooter.team] if shooter else WHITE,"cb":R.COLORS[q.team] if mode!=4 or game.session.warm else R.COLORS[1],"gun":shooter.gun if shooter else -1,"age":0.,"mine":me!=null and (shooter==me or q==me)})
	while feed.size()>5:feed.pop_front()
	if me==null:return
	if shooter==me and q!=me:
		tag_time=2.4;tag_name=q.callsign
		tag_detail="%d m"%roundi(me.visual.distance_to(q.visual))
		ping_time=.34;ping_tag=true
	if q==me:
		fallen_by=shooter.callsign if shooter else "The zone"
		fallen_detail=str(K.rifles[shooter.gun].title).split("  ")[0] if shooter else ""

# Soft shade behind the corners that carry text, so a bright sky cannot wash it out.
static var shade_tex:GradientTexture2D=make_shade()
static func make_shade()->GradientTexture2D:
	var t:=GradientTexture2D.new();var g:=Gradient.new()
	g.offsets=PackedFloat32Array([0.,.55,1.])
	g.colors=PackedColorArray([Color(.01,.016,.013,.62),Color(.01,.016,.013,.3),Color(.01,.016,.013,0)])
	t.gradient=g;t.fill=GradientTexture2D.FILL_RADIAL;t.fill_from=Vector2(.5,.5);t.fill_to=Vector2(1,.5)
	t.width=128;t.height=128
	return t
func shade(at:Vector2,extent:Vector2,a:float=1.)->void:draw_texture_rect(shade_tex,Rect2(at-extent,extent*2),false,Color(1,1,1,a))

func ink(pos:Vector2,txt:String,px:int=16,col:Color=WHITE,face:Font=Look.HEAD,align:int=HORIZONTAL_ALIGNMENT_LEFT)->float:
	var w:=face.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var x:=pos
	if align==HORIZONTAL_ALIGNMENT_CENTER:x.x-=w*.5
	elif align==HORIZONTAL_ALIGNMENT_RIGHT:x.x-=w
	x=Look.pixel(self,x)
	draw_string_outline(face,x+Vector2(0,1),txt,HORIZONTAL_ALIGNMENT_LEFT,-1,px,4,Color(0,0,0,.34*col.a))
	draw_string(face,x+Vector2(1,1),txt,HORIZONTAL_ALIGNMENT_LEFT,-1,px,Color(0,0,0,.75*col.a))
	draw_string(face,x,txt,HORIZONTAL_ALIGNMENT_LEFT,-1,px,col)
	return w
func bar(at:Vector2,w:float,share:float,col:Color,h:float=3.)->void:
	draw_rect(Rect2(at-Vector2.ONE,Vector2(w,h)+Vector2.ONE*2),Color(0,0,0,.3))
	draw_rect(Rect2(at,Vector2(w,h)),Color(1,1,1,.2))
	draw_rect(Rect2(at,Vector2(w*clampf(share,0,1),h)),col)

func _process(delta:float)->void:
	note_time-=delta;ping_time-=delta;tag_time-=delta;steel_time-=delta
	for item in feed:item.age+=delta
	feed=feed.filter(func(o):return o.age<FEED_LIFE)
	ease=move_toward(ease,1 if wheel else 0,delta*8)
	var active:bool=game.session.stage=="field" and game.menu.screen==""
	radar.visible=active and !game.bullet.playing and !wheel and !score_visible and (!game.scoped or game.tactical) and !(game.session.match_state and game.session.match_state.phase=="over")
	if game.cfg.values.meter or game.benchmark:
		if perf_frames.size()>=110:perf_frames.pop_front()
		perf_frames.append(delta*1000)
		count+=1
		fps_avg=lerpf(fps_avg,delta,1.0/mini(count,180))
		var rid:=get_viewport().get_viewport_rid()
		cpu=RenderingServer.viewport_get_measured_render_time_cpu(rid)
		gpu=RenderingServer.viewport_get_measured_render_time_gpu(rid)
	queue_redraw()

func _draw()->void:
	if !game:return
	var s=game.session
	var v=game.cfg.values
	var center:=size*.5
	if game.bullet.playing:slow_shot(v.hud)
	elif s.stage=="field" and game.menu.screen=="" and s.match_state:
		var p=s.me()
		var m=s.match_state
		if p:
			var k:float=v.hud
			var over:bool=m.phase=="over"
			var board:bool=score_visible or over
			if p.team>0 and p.alive() and !wheel and !game.tactical and !board:friends(s,v,p,center)
			if game.scoped:game.scope.draw(self,p,center,k)
			elif p.alive() and !wheel and !board and !game.tactical:reticle(p,v,center)
			if ping_time>0:hit_mark(center)
			if !board and !game.tactical and !wheel:
				if !game.scoped:compass(s,m,p,k)
				standing(s,m,p,v,k)
				kills(k)
				if p.alive():
					fallen_by="";fallen_far=0;fallen_why=""
					body_state(s,p,k)
					weapon(s,p,k)
					var low:float=center.y+size.y*(.3 if game.scoped else .13)
					if tag_time>0:tagged(low,k)
					elif steel_time>0:
						var c:=Color(WHITE,clampf(steel_time*2.5,0,1))
						ink(Vector2(center.x,low),"STEEL",int(26*k),c,Look.BOLD,HORIZONTAL_ALIGNMENT_CENTER)
						ink(Vector2(center.x,low+24*k),"%d m"%steel_far,int(18*k),Color(Look.ACCENT,c.a),Look.small_digits,HORIZONTAL_ALIGNMENT_CENTER)
				else:waiting(p,k)
			if p.danger>0:
				ink(Vector2(center.x,size.y*.3),"RETURN TO THE ZONE",int(30*k),Look.RED,Look.BOLD,HORIZONTAL_ALIGNMENT_CENTER)
				ink(Vector2(center.x,size.y*.3+34*k),"%.1f"%maxf(0,4-p.danger),int(30*k),WHITE,Look.digits,HORIZONTAL_ALIGNMENT_CENTER)
			if note_time>0 and !board:ink(Vector2(center.x,size.y*.2),caption.to_upper(),int(24*k),Color(WHITE,clampf(note_time*2.5,0,1)),Look.BOLD,HORIZONTAL_ALIGNMENT_CENTER)
			link_state(s,k)
			if s.warm and s.countdown>0 and !board:start_count(s.countdown,k)
			if board:scoreboard(s,m,p,center)
			if ease>0:wheel_draw(center,p.suit)
	if (v.meter or game.benchmark) and perf_frames.size()>0:stats(s)

# Also drawn by the bullet camera and over the lobby panel, so nobody misses it.
func start_count(left:float,k:float)->void:
	var at:=Vector2(size.x*.5,size.y*.2)
	shade(at+Vector2(0,34*k),Vector2(270*k,104*k),1.)
	ink(at,"MATCH STARTS IN",int(24*k),WHITE,Look.BOLD,HORIZONTAL_ALIGNMENT_CENTER)
	ink(at+Vector2(0,76*k),str(ceili(left)),int(82*k),Look.ACCENT,Look.digits,HORIZONTAL_ALIGNMENT_CENTER)

func tagged(y:float,k:float)->void:
	var c:=Color(WHITE,clampf(tag_time*2.5,0,1))
	ink(Vector2(size.x*.5,y),"TAGGED  "+tag_name.to_upper(),int(26*k),c,Look.BOLD,HORIZONTAL_ALIGNMENT_CENTER)
	ink(Vector2(size.x*.5,y+24*k),tag_detail,int(18*k),Color(Look.ACCENT,c.a),Look.small_digits,HORIZONTAL_ALIGNMENT_CENTER)

# The bullet camera hides the rest of the display and names the tag at the hit.
func slow_shot(k:float)->void:
	if game.bullet.final:ink(Vector2(size.x*.5,size.y*.86),game.bullet.title,int(26*k),WHITE,Look.BOLD,HORIZONTAL_ALIGNMENT_CENTER)
	elif game.bullet.struck and tag_time>0:tagged(size.y*.84,k)
	if game.session.countdown>0:start_count(game.session.countdown,k)

func friends(s,v,p,center:Vector2)->void:
	var camera:Camera3D=game.cam
	for friend in s.players.values():
		if !friend.alive() or friend.team!=p.team or friend==p:continue
		var world:Vector3=friend.visual+Vector3.UP*(friend.between(friend.HEIGHT,friend.posture)+.34)
		if camera.is_position_behind(world) or !camera.is_position_in_frustum(world):continue
		var pt:=camera.unproject_position(world)
		if game.scoped and pt.distance_to(center)>minf(size.x,size.y)*.42:continue
		var tip:=PackedVector2Array([pt+Vector2(-6,-7),pt+Vector2(6,-7),pt+Vector2(0,2)])
		if v.palette and friend.team==1:tip=PackedVector2Array([pt+Vector2(0,-10),pt+Vector2(6,-4),pt+Vector2(0,2),pt+Vector2(-6,-4)])
		draw_colored_polygon(PackedVector2Array(Array(tip).map(func(q):return pt+(q-pt)*1.45+Vector2(0,1))),Color(0,0,0,.45))
		draw_colored_polygon(tip,R.COLORS[friend.team])
		if pt.distance_to(center)<90:ink(pt+Vector2(0,-14),friend.callsign,15,WHITE,Look.HEAD,HORIZONTAL_ALIGNMENT_CENTER)

func reticle(p,v,center:Vector2)->void:
	var cross:Color=palette[v.cross]
	cross.a=v.cross_alpha
	for side in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
		draw_line(center+side*6,center+side*13,Color(0,0,0,cross.a*.42),3.6,true)
		draw_line(center+side*6.8,center+side*12.2,cross,1.6,true)
	draw_circle(center,1.3,cross)
	if p.bolt>0:
		var share:float=1.-p.bolt/K.rifles[p.gun].cycle
		draw_arc(center,21,-PI*.5,-PI*.5+TAU*share,40,Color(WHITE,cross.a*.75),1.6,true)

func hit_mark(center:Vector2)->void:
	var a:=clampf(ping_time*6.,0,1)
	var grow:=(.34-ping_time)*14. if ping_tag else 0.
	var col:=Color(Look.RED if ping_tag else WHITE,a)
	for i in 4:
		var vec:=Vector2.from_angle(PI*.25+PI*.5*i)
		draw_line(center+vec*(8+grow),center+vec*(18+grow),Color(0,0,0,a*.5),4.,true)
		draw_line(center+vec*(8+grow),center+vec*(18+grow),col,2.2,true)

# Bearings across the top. Objectives and teammates sit on it; rivals never do.
func compass(s,m,p,k:float)->void:
	var c:=Vector2(size.x*.5,EDGE+4)
	var half:=210.*k
	var span:=62.
	var actor=game.watched()
	var here:Vector3=actor.visual if actor else p.visual
	# Wide and faint, or it stands out as a dark patch against a bright sky.
	shade(c+Vector2(0,6*k),Vector2(half*1.7,72*k),.42)
	var bearing:float=fposmod(-rad_to_deg(game.cam.rotation.y),360.)
	for step in range(-13,14):
		var deg:float=(roundi(bearing/5.)+step)*5.
		var off:float=deg-bearing
		if absf(off)>span:continue
		var at:=c+Vector2(off/span*half,0)
		var a:=1.-pow(absf(off)/span,2.4)
		var d:=posmod(int(deg),360)
		var major:bool=d%45==0
		draw_line(at+Vector2(1,1),at+Vector2(1,9*k if d%15==0 else 5*k),Color(0,0,0,.45*a),1.5)
		draw_line(at,at+Vector2(0,8*k if d%15==0 else 4*k),Color(1,1,1,(.9 if d%15==0 else .5)*a),1.5)
		if major:ink(at+Vector2(0,25*k),["N","NE","E","SE","S","SW","W","NW"][int(d/45.)],int((19 if d%90==0 else 15)*k),Color(WHITE,a),Look.BOLD,HORIZONTAL_ALIGNMENT_CENTER)
		elif d%15==0:ink(at+Vector2(0,23*k),str(d),int(12*k),Color(SOFT,a),Look.small_digits,HORIZONTAL_ALIGNMENT_CENTER)
	draw_colored_polygon(PackedVector2Array([c+Vector2(-5,-9),c+Vector2(5,-9),c+Vector2(0,-2)]),Look.ACCENT)
	var points:Array=[]
	if s.warm:
		if s.plates.size()>1:points.append([Vector2(s.plates[0][0].x,s.plates[0][0].z),Color("ff9f63"),1])
	elif s.rules.mode==1:points.append([m.hill,Color("f5d76b") if m.owner<=0 else R.COLORS[m.owner],1])
	elif s.rules.mode==3:
		for t in [1,2]:points.append([m.flags[t].pos,R.COLORS[t],1])
	elif s.rules.mode==5 and m.zone<Vector2(here.x,here.z).length()+25.:points.append([Vector2.ZERO,Color("8bdaea"),1])
	if p.team>0:
		for q in s.players.values():
			if q!=actor and q.alive() and q.team==p.team:points.append([Vector2(q.visual.x,q.visual.z),R.COLORS[q.team],0])
	for item in points:
		var to:Vector2=item[0]-Vector2(here.x,here.z)
		if to.length()<1.:continue
		var off:=wrapf(rad_to_deg(atan2(to.x,-to.y))-bearing,-180.,180.)
		if !item[2] and absf(off)>span:continue
		var at:=c+Vector2(clampf(off/span,-1.,1.)*half,34*k)
		var r:float=(5.5 if item[2] else 3.)*k
		var shape:=PackedVector2Array([at+Vector2(0,-r),at+Vector2(r,0),at+Vector2(0,r),at+Vector2(-r,0)])
		draw_colored_polygon(shape,item[1])
		if item[2]:ink(at+Vector2(0,20*k),"%d m"%roundi(to.length()),int(13*k),WHITE,Look.small_digits,HORIZONTAL_ALIGNMENT_CENTER)

# Clock and score live under the map, where the eye already goes.
func standing(s,m,p,v,k:float)->void:
	var x:=EDGE
	var mapped:bool=s.rules.radar>0 and radar.sheet!=null and !game.scoped
	var y:float=EDGE+(v.map_size*k+10. if mapped else 0.)
	var w:=minf(maxf(v.map_size,150.)*k,220.*k)
	shade(Vector2(x+w*.4,y+44*k),Vector2(w*.95,92*k),.95)
	var mode:int=s.rules.mode
	var clock:String="%d:%02d"%[int(m.left)/60,int(m.left)%60] if m.phase=="live" else "WARM-UP"
	var late:bool=m.phase=="live" and m.left<30
	ink(Vector2(x,y+24*k),clock,int(28*k),Look.RED if late else WHITE,Look.digits)
	if !s.warm:ink(Vector2(x+w,y+23*k),"OVERTIME" if m.extra else R.MODES[mode].to_upper(),int(14*k),Look.WARN if m.extra else SOFT,Look.HEAD,HORIZONTAL_ALIGNMENT_RIGHT)
	y+=36*k
	var lines:Array=[]
	if s.warm:
		var set_ready:int=s.people.values().filter(func(o):return o.ready).size()
		var mine:Dictionary=s.people.get(s.local_id,{})
		lines=[["Hunters ready",-1.,"%d / %d"%[set_ready,s.people.size()],WHITE],["%s   %s"%[game.cfg.key_title("ready"),"You are ready" if mine.get("ready",false) else "Ready up"],-1.,"",Look.ACCENT],["%s   Lobby"%game.cfg.key_title("lobby"),-1.,"",SOFT],["You start the match" if s.is_host else "Waiting for the host to start" if s.hosted() else "Starts when all are ready",-1.,"",SOFT]]
	elif m.phase!="live":lines=[["Waiting for another hunter",-1.,"",SOFT]]
	elif R.teamed(s.rules) and mode!=5:
		for t in [p.team,3-p.team]:lines.append([R.team(mode,t),m.scores[t]/float(maxi(1,s.rules.limit)),str(int(m.scores[t])),R.COLORS[t]])
	elif mode==4:
		for t in [1,2]:
			var n:int=s.players.values().filter(func(o):return o.team==t).size()
			lines.append([R.team(mode,t),n/float(maxi(1,s.players.size())),str(n),R.COLORS[t]])
	elif mode==5:
		lines=[["Hunters left",-1.,str(s.players.values().filter(func(o):return o.alive()).size()),WHITE],["Zone",-1.,"%d m"%int(m.zone*2),WHITE]]
	else:
		var lead=null
		for o in s.players.values():
			if o!=p and (lead==null or o.score>lead.score):lead=o
		lines=[["You",p.score/float(maxi(1,s.rules.limit)),str(p.score),Look.ACCENT]]
		if lead:lines.append([lead.callsign,lead.score/float(maxi(1,s.rules.limit)),str(lead.score),WHITE])
	for item in lines:
		ink(Vector2(x,y+15*k),str(item[0]).to_upper(),int(15*k),item[3] if item[1]<0 else WHITE,Look.HEAD)
		ink(Vector2(x+w,y+15*k),item[2],int(18*k),WHITE,Look.small_digits,HORIZONTAL_ALIGNMENT_RIGHT)
		if item[1]>=0:
			bar(Vector2(x,y+21*k),w,item[1],item[3],2.)
		y+=29*k
	var hint:String=""
	if mode==1 and m.phase=="live":hint="Hill contested" if m.owner<0 else R.team(mode,m.owner)+" holds the hill" if m.owner else "Hill open"
	elif mode==3 and p.team>0:hint="Your flag is stolen" if m.flags[p.team].by else "Your flag is down" if m.flags[p.team].timer>0 else ""
	if hint:ink(Vector2(x,y+15*k),hint.to_upper(),int(15*k),Look.WARN if mode==3 else SOFT)

func rifle_mark(at:Vector2,k:float,col:Color)->void:
	var u:=k*.95
	for pair in [[Vector2(0,1),Color(0,0,0,.5*col.a)],[Vector2.ZERO,col]]:
		var o:Vector2=at+pair[0]
		draw_line(o+Vector2(8,0)*u,o+Vector2(34,0)*u,pair[1],2.*u)
		draw_colored_polygon(PackedVector2Array([o+Vector2(0,1)*u,o+Vector2(9,-2)*u,o+Vector2(17,-2)*u,o+Vector2(17,2.6)*u,o+Vector2(8,2.4)*u,o+Vector2(0,6)*u]),pair[1])
		draw_line(o+Vector2(9,-5)*u,o+Vector2(19,-5)*u,pair[1],2.4*u)

func kills(k:float)->void:
	var y:=size.y-EDGE-118*k
	for i in range(feed.size()-1,-1,-1):
		var f:Dictionary=feed[i]
		var a:=clampf((FEED_LIFE-f.age)*2.,0,1)*clampf(f.age*9.,0,1)
		var px:=int(17*k)
		var x:=EDGE
		if f.mine:draw_rect(Rect2(x-8,y-17*k,3,22*k),Color(Look.ACCENT,a))
		if f.a:
			x+=ink(Vector2(x,y),f.a,px,Color(f.ca,a))+10*k
			rifle_mark(Vector2(x,y-6*k),k,Color(WHITE,a*.9));x+=44*k
		x+=ink(Vector2(x,y),f.b,px,Color(f.cb,a))
		if !f.a:ink(Vector2(x+8*k,y),"left the zone",px,Color(SOFT,a),Look.THIN)
		y-=25*k

func body_state(s,p,k:float)->void:
	var at:=Vector2(EDGE,size.y-EDGE)
	shade(at+Vector2(60*k,-14*k),Vector2(150*k,62*k),.8)
	# A small figure: upright, kneeling or flat.
	var c:=at+Vector2(17,-17)*k
	var pose:int=clampi(roundi(p.posture),0,2)
	for pair in [[Vector2(1,1),Color(0,0,0,.5)],[Vector2.ZERO,WHITE]]:
		var o:Vector2=c+pair[0]
		var col:Color=pair[1]
		var limb:=3.6*k
		var parts:Array=[]
		match pose:
			0:parts=[[Vector2(0,-9),Vector2(0,3)],[Vector2(0,3),Vector2(-4,17)],[Vector2(0,3),Vector2(4,17)],[Vector2(0,-7),Vector2(8,-2)]]
			1:parts=[[Vector2(-1,-3),Vector2(-3,8)],[Vector2(-3,8),Vector2(6,8)],[Vector2(6,8),Vector2(6,17)],[Vector2(-3,8),Vector2(-9,17)],[Vector2(-1,-1),Vector2(9,1)]]
			2:parts=[[Vector2(5,12),Vector2(-9,14)],[Vector2(-9,14),Vector2(-20,16)],[Vector2(5,12),Vector2(12,16)]]
		for line in parts:
			draw_line(o+line[0]*k,o+line[1]*k,col,limb,true)
			draw_circle(o+line[1]*k,limb*.5,col)
		draw_circle(o+[Vector2(0,-15),Vector2(0,-9),Vector2(11,8)][pose]*k,4.*k,col)
	# How far your own movement carries. It says nothing about anybody else.
	hush=lerpf(hush,game.sound.carry(p),.18)
	var x:float=at.x+50*k
	ink(Vector2(x,at.y-22*k),"NOISE",int(13*k),SOFT)
	for i in 5:
		var lit:bool=hush>[1.5,7.,15.,24.,33.][i]
		var h:=(5.+i*2.6)*k
		draw_rect(Rect2(x+i*9*k,at.y-h,5*k,h),(Look.WARN if i>2 else WHITE) if lit else Color(1,1,1,.2))
	x+=66*k
	if p.full_hp(s.rules)>1:
		ink(Vector2(x,at.y-22*k),"HEALTH",int(13*k),SOFT)
		for i in p.full_hp(s.rules):draw_rect(Rect2(x+i*15*k,at.y-7*k,12*k,7*k),Look.RED if i<p.hp else Color(1,1,1,.2))
		x+=(15*p.full_hp(s.rules)+20)*k
	if s.rules.stamina>0 and p.energy<1:
		ink(Vector2(x,at.y-22*k),"SPRINT",int(13*k),SOFT)
		bar(Vector2(x,at.y-4),80*k,p.energy,WHITE)
	if p.protection>.05:
		var w:=120*k
		ink(Vector2(size.x*.5,at.y-12*k),"PROTECTED",int(15*k),Look.ACCENT,Look.HEAD,HORIZONTAL_ALIGNMENT_CENTER)
		bar(Vector2(size.x*.5-w*.5,at.y-4),w,p.protection/maxf(.1,s.rules.protect),Look.ACCENT,2.)

func weapon(s,p,k:float)->void:
	var at:=size-Vector2.ONE*EDGE
	shade(at+Vector2(-66*k,-24*k),Vector2(165*k,78*k),.8)
	var rifle=K.rifles[p.gun]
	var full:int=p.full(s.rules)
	var low:bool=p.magazine<=1 and p.reload<=0
	var w:=ink(at,"/ %d"%full,int(20*k),SOFT,Look.small_digits,HORIZONTAL_ALIGNMENT_RIGHT)
	var n:=ink(at-Vector2(w+8*k,0),str(p.magazine),int(58*k),Look.WARN if low else WHITE,Look.digits,HORIZONTAL_ALIGNMENT_RIGHT)
	ink(at-Vector2(0,53*k),str(rifle.title).split("  ")[0].to_upper()+("" if game.scoped else "   %d×"%game.magnification()),int(16*k),SOFT,Look.HEAD,HORIZONTAL_ALIGNMENT_RIGHT)
	var x:float=at.x-w-n-24*k
	if p.reload>0:
		var width:=92*k
		ink(Vector2(x-width,at.y-14*k),"RELOADING",int(15*k),WHITE)
		bar(Vector2(x-width,at.y-4),width,1.-p.reload/rifle.reload_time,Look.ACCENT)
	else:
		for i in full:draw_rect(Rect2(x-(full-i)*8*k,at.y-16*k,4*k,16*k),WHITE if i<p.magazine else Color(1,1,1,.2))

func waiting(p,k:float)->void:
	var c:=Vector2(size.x*.5,size.y*.68)
	if p.out:
		ink(c,"WATCHING  "+game.watch_label().to_upper(),int(28*k),WHITE,Look.BOLD,HORIZONTAL_ALIGNMENT_CENTER)
		ink(c+Vector2(0,28*k),"%s to change view"%game.cfg.key_title("interact"),int(17*k),SOFT,Look.HEAD,HORIZONTAL_ALIGNMENT_CENTER)
		return
	if fallen_by:
		ink(c,"TAGGED BY  "+fallen_by.to_upper(),int(30*k),WHITE,Look.BOLD,HORIZONTAL_ALIGNMENT_CENTER)
		if fallen_detail:ink(c+Vector2(0,27*k),fallen_detail.to_upper(),int(17*k),SOFT,Look.HEAD,HORIZONTAL_ALIGNMENT_CENTER)
		if fallen_far:ink(c+Vector2(0,-38*k),"SHOT FROM ABOUT %d M"%fallen_far,int(19*k),Look.ACCENT,Look.HEAD,HORIZONTAL_ALIGNMENT_CENTER)
	if fallen_why:ink(c+Vector2(0,112*k),fallen_why.to_upper(),int(16*k),SOFT,Look.HEAD,HORIZONTAL_ALIGNMENT_CENTER)
	ink(c+Vector2(0,82*k),"%.1f"%maxf(0,p.respawn),int(46*k),Look.ACCENT,Look.digits,HORIZONTAL_ALIGNMENT_CENTER)

func stats(s)->void:
	var pos:=Vector2(size.x-EDGE-286,EDGE if game.menu.screen=="" else 84.)
	draw_rect(Rect2(pos,Vector2(286,126)),Look.SHADE)
	ink(pos+Vector2(12,26),"%d FPS"%Engine.get_frames_per_second(),22,Look.ACCENT,Look.digits)
	ink(pos+Vector2(274,25),"AVG %d    %.1f ms"%[roundi(1/maxf(.001,fps_avg)),perf_frames.back()],15,WHITE,Look.small_digits,HORIZONTAL_ALIGNMENT_RIGHT)
	ink(pos+Vector2(12,48),"CPU %.1f    GPU %.1f    VRAM %d MB"%[cpu,gpu,Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/1048576],15,SOFT,Look.small_digits)
	ink(pos+Vector2(12,69),"PING %d ms    LOSS %d%%    PLAYERS %d    DRAWS %d"%[s.ping,roundi(s.loss*100),s.players.size(),Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)],15,SOFT,Look.small_digits)
	for i in range(1,perf_frames.size()):
		draw_line(pos+Vector2(12+(i-1)*2.4,118-minf(42,perf_frames[i-1])),pos+Vector2(12+i*2.4,118-minf(42,perf_frames[i])),Look.ACCENT,1.4)

func verdict(s,m,p)->Array:
	var r:String=m.result
	if r=="Draw":return ["DRAW",WHITE]
	if !r.ends_with(" wins"):return ["MATCH ENDED",WHITE]
	var winner:=r.trim_suffix(" wins")
	var own:bool=winner==(R.team(s.rules.mode,p.team) if p.team else p.callsign)
	return ["VICTORY",Look.ACCENT] if own else ["DEFEAT",Look.RED]

func scoreboard(s,m,me,c:Vector2)->void:
	var over:bool=m.phase=="over"
	draw_rect(Rect2(Vector2.ZERO,size),Color(.02,.027,.023,.8 if over else .62))
	var group:Array=s.players.values()
	var split:bool=me.team>0
	group.sort_custom(func(a,b):return a.score>b.score if a.team==b.team or !split else a.team==me.team)
	var row:=34.
	var left:=c.x-390.;var right:=c.x+390.
	var y:float=maxf(110.,c.y-(group.size()*row+170)*.5)
	var head:Array=verdict(s,m,me) if over else ["WARM-UP" if s.warm else R.MODES[s.rules.mode].to_upper(),WHITE]
	ink(Vector2(left,y),head[0],76 if over else 46,head[1],Look.BOLD)
	ink(Vector2(right,y),"Lobby in %d"%ceili(m.left) if over else R.place(s.rules),20,Look.DIM,Look.HEAD,HORIZONTAL_ALIGNMENT_RIGHT)
	y+=30
	ink(Vector2(left+2,y),m.result if over else "Tags do not count until the match starts." if s.warm else R.HINT[s.rules.mode],18,Look.DIM,Look.THIN)
	y+=44
	var cols:=[right-300,right-200,right-100]
	ink(Vector2(left+14,y),"HUNTER",15,Look.DIM)
	for i in 3:ink(Vector2(cols[i],y),["POINTS" if s.rules.mode==6 else "TAGS","FALLS","RATIO"][i],15,Look.DIM,Look.HEAD,HORIZONTAL_ALIGNMENT_RIGHT)
	y+=12
	var last:int=-1
	for p in group:
		if split and last>=0 and p.team!=last:y+=12
		last=p.team
		draw_rect(Rect2(left,y,780,row-3),Color(Look.ACCENT,.16) if p==me else Color(1,1,1,.05))
		draw_rect(Rect2(left,y,3,row-3),R.COLORS[p.team] if p.team else Color(1,1,1,.3))
		var base:=y+22
		var tint:=WHITE if p.alive() or over else Color(WHITE,.45)
		ink(Vector2(left+14,base),p.callsign,20,tint)
		if split:ink(Vector2(left+330,base),R.team(s.rules.mode,p.team).to_upper(),15,R.COLORS[p.team])
		ink(Vector2(cols[0],base),str(p.score),20,tint,Look.small_digits,HORIZONTAL_ALIGNMENT_RIGHT)
		ink(Vector2(cols[1],base),str(p.falls),20,tint,Look.small_digits,HORIZONTAL_ALIGNMENT_RIGHT)
		ink(Vector2(cols[2],base),"%.1f"%(p.score/float(maxi(1,p.falls))),20,tint,Look.small_digits,HORIZONTAL_ALIGNMENT_RIGHT)
		if p.pid==1:ink(Vector2(right-16,base),"HOST",15,Look.DIM,Look.HEAD,HORIZONTAL_ALIGNMENT_RIGHT)
		elif p.lag>0:
			ink(Vector2(right-16,base),str(p.lag),15,Look.DIM,Look.small_digits,HORIZONTAL_ALIGNMENT_RIGHT)
			signal_bars(Vector2(right-76,base),p.lag)
		y+=row

# Four bars: full below 60 ms, one from 220.
func signal_bars(at:Vector2,lag:int)->void:
	var level:=4 if lag<60 else 3 if lag<120 else 2 if lag<220 else 1
	var tint:Color=Look.RED if level==1 else Look.WARN if level==2 else WHITE
	for i in 4:draw_rect(Rect2(at.x+i*6.,at.y-4.-i*3.5,4.,4.+i*3.5),tint if i<level else Color(WHITE,.2))
# Shown only while something is wrong with the connection.
func link_state(s,k:float)->void:
	if s.is_host or s.stage!="field":return
	var word:="CONNECTION INTERRUPTED" if s.silence>1. else "PACKET LOSS  %d%%"%roundi(s.loss*100) if s.loss>.05 else "SLOW CONNECTION  %d ms"%s.ping if s.ping>250 else ""
	if word.is_empty():return
	ink(Vector2(size.x*.5,112.*k),word,int(20*k),Look.RED if s.silence>1. else Look.WARN,Look.HEAD,HORIZONTAL_ALIGNMENT_CENTER)
func wheel_draw(center:Vector2,skin:int)->void:
	var r:float=minf(size.y*.355,309)*(.9+.1*ease)
	draw_rect(Rect2(Vector2.ZERO,size),Color(.02,.027,.023,.5*ease))
	draw_arc(center,r*.79,0,TAU,120,Color(.02,.027,.023,.74*ease),r*.42,true)
	var delta:=get_local_mouse_position()-center
	var n:=K.NAMES.size()
	hovered=K.ORDER[posmod(roundi((delta.angle()+PI/2)*n/TAU),n)] if delta.length()>r*.32 else skin
	var arm:=K.ORDER.find(hovered)*TAU/n-PI*.5
	draw_arc(center,r*1.0,arm-PI/n,arm+PI/n,24,Look.ACCENT,3.,true)
	draw_arc(center,r*.79,arm-PI/n,arm+PI/n,24,Color(1,1,1,.1),r*.42,true)
	for place in n:
		var i:int=K.ORDER[place]
		var vec:=Vector2.from_angle(place*TAU/n-PI*.5)
		var c:=center+vec*r*.79
		var radius:=r*.102
		draw_circle(c,radius,K.tint(i,1).darkened(.3))
		if K.strand(i):
			for j in 44:
				var x:=((j*7)%44/43.*2.-1.)*radius*.86
				var tall:=sqrt(maxf(0.,radius*radius*.86-x*x))
				var line:=PackedVector2Array()
				for q in 7:line.append(c+Vector2(x+sin(q*1.3+j*2.1)*2.,lerpf(-tall,tall,q/6.)))
				draw_polyline(line,(Color(K.ACCENT[i-K.STRANDS]) if j%5==0 else K.tint(i,1+j%4)).darkened(.3*(1.-j/44.)),2.,true)
		else:for j in 90:
			var base:=c+Vector2.from_angle(j*2.39996)*radius*.9*sqrt((j+.5)/90.)
			draw_line(base,base+Vector2.from_angle(1.+sin(j*7.3)*.8)*radius*.2,K.tint(i,j*3+j/7).darkened(.12*(j%3)),3.4)
		draw_arc(c,radius,0,TAU,40,Color(1,1,1,.16*ease),1.,true)
		if i==skin:draw_arc(c,radius+3,0,TAU,48,WHITE,2.,true)
		if i<10:ink(center+vec*r*1.09+Vector2(0,5),str((i+1)%10),16,Look.ACCENT if i==hovered else Look.DIM,Look.small_digits,HORIZONTAL_ALIGNMENT_CENTER)
	ink(center+Vector2(0,-4),K.NAMES[hovered].to_upper(),24,WHITE,Look.BOLD,HORIZONTAL_ALIGNMENT_CENTER)
	ink(center+Vector2(0,22),"Click, or press 1 to 0 for the first ten",15,Look.DIM,Look.THIN,HORIZONTAL_ALIGNMENT_CENTER)
