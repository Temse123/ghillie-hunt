class_name FieldNotes
extends Control
# The hunter's own notes, top right: the contract and its rough sector, crows, and
# how exposed you are. Medals show briefly below the sight, and the card with your
# best shots closes a match. It only reads; nothing here changes the game for others.
const Look=preload("res://scripts/ui/look.gd")
const K=preload("res://resources/kit.gd")
const R=preload("res://resources/rules.gd")
const SOFT=Color("d2d8d3")
const WAYS=["North","North-east","East","South-east","South","South-west","West","North-west"]
const BANDS=["within 60 m","60 to 130 m","beyond 130 m"]
const MEDALS={"ghost":"Ghost","long":"Long Shot","close":"Close Stalk","counter":"Counter-Sniper","cold":"Cold Bore"}
const WHY={"ghost":"Second tag in one life, from a new place","long":"A tag from 120 m or more","close":"A tag within 12 m, without a hurry","counter":"They had just fired","cold":"First round, from 60 m or more"}
var game
var target:=0
var sector:=-1
var band:=-1
var told:=0.
var warn:=0.
# You have stayed in one place so long that your hunter hears of it more often.
var settled:=false
var fired:=-99.
# Hunter to where the crows circle.
var crows:={}
var croak:=0.
var medal:={}
var others:={}
var paid:=0.
var card:={}
var exposure:=0.
var reason:=""
var next:=0.

func setup(g):
	game=g
	mouse_filter=MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	g.session.effect.connect(heard)
	g.session.fresh.connect(wipe)
	return self

func wipe()->void:
	for pid in crows.keys():birds(pid,crows[pid],false)
	target=0;sector=-1;band=-1;warn=0.;settled=false;fired=-99.;medal={};others={};paid=0.;card={}

func heard(kind:String,a:Array)->void:
	match kind:
		"contract":
			if a[0]!=target:
				target=a[0];sector=-1;band=-1
				if target:game.sound.ui("contract")
			elif a[1]>=0:game.sound.ui("mark")
			if a[1]>=0:sector=a[1];band=a[2];told=0.
		"settled":
			settled=a[0]
			if settled:game.sound.ui("note")
		"shot":
			if a[0]==game.session.local_id:fired=Time.get_ticks_msec()*.001
		"down":
			if a[1]==game.session.local_id and !game.session.warm:game.hud.fallen_why=verdict()
		"paid":paid=3.6
		"shot_far":game.hud.fallen_far=a[0]
		"restless":
			warn=a[0]
			if warn>0.:game.sound.ui("note")
		"crows":
			birds(a[0],a[1],a[2])
			if a[2]:croak=0.
			if a[0]==game.session.local_id:warn=0.
		"medal":
			if a[0]==game.session.local_id:
				medal={"key":a[1],"far":a[2],"left":4.2};game.sound.ui("medal")
			else:
				var p=game.session.players.get(a[0])
				if p:others={"text":"%s   %s"%[p.callsign,MEDALS.get(a[1],"")],"left":4.}
		"debrief":card=a[0]

func birds(pid:int,at:Vector3,on:bool)->void:
	if on:crows[pid]=at
	else:crows.erase(pid)
	if is_instance_valid(game.field) and game.field.fauna and game.field.fauna.has_method("crows"):game.field.fauna.crows(at,on,pid)

func _process(dt:float)->void:
	var s=game.session
	visible=s.stage=="field" and s.match_state!=null and game.menu.screen=="" and !game.bullet.playing
	if s.stage!="field" or !s.match_state:return
	told+=dt;warn=maxf(0.,warn-dt)
	croak-=dt
	if croak<=0. and !crows.is_empty():
		croak=7.
		if game.sound.has_method("pick") or game.sound.bank.has("crows"):for at in crows.values():game.sound.emit("crows",at+Vector3.UP*14.)
	next-=dt
	if next<=0.:
		next=.2
		var p=s.me()
		if p and p.alive() and is_instance_valid(game.field) and game.field.built:gauge(p)
	if !visible:return
	# The bullet camera has the screen to itself, so these wait for it.
	paid-=dt
	for item in [medal,others]:
		if item:item.left-=dt
	if medal and medal.left<=0.:medal={}
	if others and others.left<=0.:others={}
	queue_redraw()

func verdict()->String:
	if crows.has(game.session.local_id):return "Crows were circling over you"
	if Time.get_ticks_msec()*.001-fired<8.:return "You had just fired"
	return {"Moving":"You were moving","Standing tall":"You were standing tall","No cover near":"You had no cover near","In full light":"You were in full light"}.get(reason,"You were well hidden")

# How much you show, from your own light, stance, movement and the cover beside you.
func gauge(p)->void:
	var f=game.field
	var at:Vector3=p.visual
	var day:float=game.clock.daylight
	var light:=clampf(.12+.88*day*(1.-.7*f.overhead(at,game.clock.sun.global_basis.z)),0.,1.)
	var tall:float=lerpf(1.,.5,p.posture) if p.posture<1. else lerpf(.5,.14,p.posture-1.)
	var speed:=Vector2(p.velocity.x,p.velocity.z).length()
	var motion:float=smoothstep(.2,6.,speed)
	var hide:=shelter(f,at,p.posture)
	exposure=clampf((.24+.42*tall+.5*motion)*(.4+.6*light)*(1.-.62*hide),0.,1.)
	var most:=.22
	reason="Well hidden"
	for pair in [["Moving",motion*.9],["Standing tall",(tall-.5)*.9],["No cover near",(.5-hide)*.8],["In full light",(light-.6)*.7]]:
		if exposure>.2 and pair[1]>most*.6:most=pair[1]/.6;reason=pair[0]

static func shelter(f,at:Vector3,posture:float)->float:
	var here:=Vector2(at.x,at.z)
	# Grass hides whoever is low in it. Trunks, bushes and rocks hide anyone beside them.
	var grass:float=smoothstep(.9,2.4,f.trail(at.x,at.z))*lerpf(.12,.85,posture*.5)
	if f.water_distance(at.x,at.z)<.3 or f.near_hut(here,3.4):grass=0.
	var best:=0.
	var key:=Vector2i(floori(at.x/8.),floori(at.z/8.))
	for dx in range(-1,2):
		for dz in range(-1,2):
			for item in f.cells.get(key+Vector2i(dx,dz),[]):
				var gap:float=here.distance_to(Vector2(item.x,item.z))-item.y
				best=maxf(best,(1.-smoothstep(.4,2.2,gap))*clampf(item.y+.35,.45,1.))
	if f.near_hut(here,4.6):best=maxf(best,.7)
	return clampf(maxf(grass,best)+.35*minf(grass,best),0.,1.)

func ink(at:Vector2,txt:String,px:float,col:Color,face:Font=Look.HEAD,align:int=HORIZONTAL_ALIGNMENT_RIGHT)->float:
	var w:=face.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,int(px)).x
	if align==HORIZONTAL_ALIGNMENT_RIGHT:at.x-=w
	elif align==HORIZONTAL_ALIGNMENT_CENTER:at.x-=w*.5
	at=Look.pixel(self,at)
	draw_string_outline(face,at+Vector2(0,1),txt,HORIZONTAL_ALIGNMENT_LEFT,-1,int(px),4,Color(0,0,0,.34*col.a))
	draw_string(face,at+Vector2(1,1),txt,HORIZONTAL_ALIGNMENT_LEFT,-1,int(px),Color(0,0,0,.75*col.a))
	draw_string(face,at,txt,HORIZONTAL_ALIGNMENT_LEFT,-1,int(px),col)
	return w

func _draw()->void:
	if !game:return
	var s=game.session
	var m=s.match_state
	var p=s.me()
	if !m or !p:return
	if m.phase=="over":debrief(s,p);return
	if game.hud.wheel or game.hud.score_visible or game.tactical:return
	var k:float=game.cfg.values.hud
	var x:=size.x-30.
	var y:=30.+(136. if game.cfg.values.meter else 0.)
	if !p.out:
		var hunting:bool=s.rules.mode==6 and !s.warm and m.phase=="live"
		var tall:=(104. if hunting else 0.)+(36. if p.alive() else 0.)+(46. if p.alive() and (warn>0. or settled or crows.has(s.local_id)) else 0.)
		if tall:
			var half:=Vector2(200,tall*.5+46.)*k
			draw_texture_rect(game.hud.shade_tex,Rect2(Vector2(x-96*k,y+tall*.5*k)-half,half*2.),false,Color(1,1,1,.72))
		if hunting:y=contract(s,p,x,y,k)
		if p.alive():
			y=exposed(x,y,k)
			if crows.has(s.local_id):
				ink(Vector2(x,y+22*k),"CROWS ABOVE YOU",18*k,Look.WARN,Look.BOLD)
				ink(Vector2(x,y+40*k),"Leave this spot, 15 m is enough",14*k,SOFT)
			elif warn>0.:
				ink(Vector2(x,y+22*k),"MOVE ON",18*k,Look.WARN,Look.BOLD)
				ink(Vector2(x,y+40*k),"Crows gather in %d s"%ceili(warn),14*k,SOFT)
			elif settled:
				ink(Vector2(x,y+22*k),"HERE TOO LONG",18*k,Look.WARN,Look.BOLD)
				ink(Vector2(x,y+40*k),"Your hunter gets more reports",14*k,SOFT)
	honours(k)

func contract(s,p,x:float,y:float,k:float)->float:
	var dial:=Vector2(x-30*k,y+34*k)
	var left:=x-74*k
	ink(Vector2(left,y+13*k),"CONTRACT",13*k,SOFT)
	var q=s.players.get(target)
	compass(dial,k,q!=null and sector>=0)
	if q==null:
		ink(Vector2(left,y+35*k),"AWAITING ORDERS",19*k,SOFT,Look.BOLD)
		return y+82*k
	ink(Vector2(left,y+36*k),q.callsign.to_upper(),23*k,Look.TEXT,Look.BOLD)
	ink(Vector2(left,y+54*k),"%s, %s"%[WAYS[sector],BANDS[band]] if sector>=0 else "Sector to follow",15*k,Look.ACCENT if sector>=0 else SOFT)
	if sector>=0:ink(Vector2(left,y+71*k),"Reported %d s ago"%int(told) if told>=2. else "Reported just now",13*k,SOFT)
	if p.alive():ink(Vector2(x,y+93*k),"Someone holds yours",14*k,SOFT)
	return y+106*k

# Turned to your own view: the lit field is ahead of you when it is at the top.
func compass(c:Vector2,k:float,lit:bool)->void:
	var turn:float=game.cam.rotation.y
	for i in 3:draw_arc(c,(9.+i*9.)*k,0,TAU,40,Color(1,1,1,.26),1.,true)
	var north:=Vector2.UP.rotated(turn)
	draw_line(c+north*25*k,c+north*31*k,Look.TEXT,2.,true)
	if lit:
		var a:=sector*PI/4+turn-PI*.5
		var shape:=PackedVector2Array()
		for i in 9:shape.append(c+Vector2.from_angle(a+(i-4)*PI/32)*(band+1)*9.*k)
		for i in range(8,-1,-1):shape.append(c+Vector2.from_angle(a+(i-4)*PI/32)*maxf(band*9.,1.)*k)
		draw_colored_polygon(shape,Color(Look.ACCENT,.9 if told>1.2 else .5+.4*absf(sin(told*8.))))
	draw_circle(c,2.*k,Look.TEXT)

func exposed(x:float,y:float,k:float)->float:
	ink(Vector2(x,y+14*k),"EXPOSURE",13*k,SOFT)
	var n:=clampi(ceili(exposure*5.-.15),1,5)
	for i in 5:draw_rect(Rect2(x-(5-i)*15*k+3*k,y+20*k,12*k,5*k),(Look.WARN if n>3 else Look.TEXT) if i<n else Color(1,1,1,.2))
	ink(Vector2(x-80*k,y+27*k),reason,14*k,Look.WARN if n>3 else SOFT)
	return y+34*k

func honours(k:float)->void:
	var y:float=size.y*(.8 if game.scoped else .63)+70*k
	# The lower half then tells who tagged you.
	if !game.session.me().alive():y=size.y*.34
	if medal:
		var a:=clampf(medal.left*2.5,0.,1.)
		var title:String=MEDALS.get(medal.key,"").to_upper()
		var w:=ink(Vector2(size.x*.5,y),title,24*k,Color(Look.TEXT,a),Look.BOLD,HORIZONTAL_ALIGNMENT_CENTER)
		for side in [-1.,1.]:draw_line(Vector2(size.x*.5+side*(w*.5+12*k),y-8*k),Vector2(size.x*.5+side*(w*.5+44*k),y-8*k),Color(Look.ACCENT,a*.8),2.)
		ink(Vector2(size.x*.5,y+20*k),"%s   ·   %d m"%[WHY.get(medal.key,""),medal.far],15*k,Color(SOFT,a),Look.HEAD,HORIZONTAL_ALIGNMENT_CENTER)
		y+=46*k
	if paid>0.:ink(Vector2(size.x*.5,y),"CONTRACT DONE   +3",18*k,Color(Look.ACCENT,clampf(paid*2.5,0.,1.)),Look.BOLD,HORIZONTAL_ALIGNMENT_CENTER)
	if others:ink(Vector2(size.x-30,size.y-140*k),others.text,15*k,Color(SOFT,clampf(others.left*2.5,0.,1.)))

# Under the scoreboard when a match has ended.
func debrief(s,p)->void:
	if card.is_empty() or !card.has(p.pid):return
	var mine:Array=card[p.pid]
	var n:int=s.players.size()
	var c:=size*.5
	var y:float=minf(maxf(110.,c.y-(n*34.+170.)*.5)+86.+n*34.+(24. if p.team else 14.),size.y-112.)
	var cells:=[["Longest shot","%d m"%mine[0] if mine[0] else "None"],["Closest stalk","%d m"%mine[1] if mine[0] else "None"],["Accuracy","%d%%   (%d of %d)"%[roundi(100.*mine[3]/mine[2]),mine[3],mine[2]] if mine[2] else "No rounds"],["Stones thrown",str(mine[4])]]
	if s.rules.mode==6:cells.append(["Contracts",str(mine[5])])
	var w:=780./cells.size()
	draw_rect(Rect2(c.x-390,y,780,58),Color(1,1,1,.05))
	for i in cells.size():
		ink(Vector2(c.x-390+i*w+14,y+22),cells[i][0].to_upper(),14,Look.DIM,Look.HEAD,HORIZONTAL_ALIGNMENT_LEFT)
		ink(Vector2(c.x-390+i*w+14,y+46),cells[i][1],21,Look.TEXT,Look.small_digits,HORIZONTAL_ALIGNMENT_LEFT)
	var far:=0;var near:=0
	for pid in card:
		if !s.players.has(pid) or !card[pid][0]:continue
		if !far or card[pid][0]>card[far][0]:far=pid
		if !near or card[pid][1]<card[near][1]:near=pid
	if far:ink(Vector2(c.x-390,y+82),"Best of the match:  %s, %d m   ·   closest %s, %d m"%[s.players[far].callsign,card[far][0],s.players[near].callsign,card[near][1]],16,Look.DIM,Look.HEAD,HORIZONTAL_ALIGNMENT_LEFT)
