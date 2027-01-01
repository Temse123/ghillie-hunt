class_name HuntMenus
extends Control
const R=preload("res://resources/rules.gd")
const K=preload("res://resources/kit.gd")
const P=preload("res://scripts/settings/preferences.gd")
const Atlas=preload("res://resources/atlas.gd")
const Radar=preload("res://scripts/ui/radar.gd")
const Look=preload("res://scripts/ui/look.gd")
const Stepper=preload("res://scripts/ui/stepper.gd")
const Swatch=preload("res://scripts/ui/swatch.gd")
const ACCENT=Look.ACCENT
const INK=Look.INK
const TEXT=Look.TEXT
const DIM=Look.DIM
const EDGE=.055
var game
var cfg
var screen:String="loading"
var last:String=""
var from_page:String="home"
var maps_from:String="home"
# The picture behind every page outside a match.
const TITLE=preload("res://resources/menu/title.webp")
var shot:TextureRect
var about:Label
var rules:=R.DEFAULT.duplicate()
var page:int=0
var pane:VBoxContainer
var roster:VBoxContainer
var note:Label
var code:String=""
var callbox:LineEdit
var binding:String=""
var timer:float=0
var counter:Label
var online_label:Label
var online_button:Button
var online_copy:Button
var lan_label:Label
var tally:Label
var ready_button:Button
var start_button:Button
var detail_title:Label
var detail_text:Label
var detail_cost:Label
var options_before:Dictionary
var load_meter:ProgressBar
var rotary:bool=false
var rotating:bool=false
# Changing the rules of an open room, on the page that also creates one.
var editing:bool=false
var greeted:bool=false
var shown_rules:int=0
# Setting id to the control that edits it, for the page on show.
var controls:Dictionary={}
var samples:HBoxContainer
var preview_gear:Array=[0,0,-1,0]
var fade:Tween
var knob:ImageTexture

func init(g)->void:
	game=g;cfg=g.cfg
	rules=R.complete(R.DEFAULT.merged(cfg.house,true))
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	theme=Theme.new()
	theme.default_font=Look.BODY
	theme.default_font_size=16
	theme.set_color("font_color","Label",TEXT)
	theme.set_stylebox("normal","LineEdit",Look.box(Color(1,1,1,.055),12,Color(1,1,1,.22),0,1))
	theme.set_stylebox("focus","LineEdit",Look.box(Color(1,1,1,.03),12,ACCENT,0,2))
	theme.set_color("font_color","LineEdit",TEXT)
	theme.set_color("font_placeholder_color","LineEdit",Color(DIM,.62))
	theme.set_color("caret_color","LineEdit",ACCENT)
	theme.set_color("selection_color","LineEdit",Color(ACCENT,.32))
	theme.set_stylebox("panel","TooltipPanel",Look.box(Color("131714")))
	for pair in [["background",Look.FAINT],["fill",ACCENT]]:
		var strip:=Look.box(pair[1],0);strip.content_margin_top=0;strip.content_margin_bottom=0
		theme.set_stylebox(pair[0],"ProgressBar",strip)
	theme.set_font_size("font_size","ProgressBar",1)
	var track:=Look.box(Color(1,1,1,.16),0);track.content_margin_top=1;track.content_margin_bottom=1
	var used:=Look.box(ACCENT,0);used.content_margin_top=1;used.content_margin_bottom=1
	theme.set_stylebox("slider","HSlider",track)
	theme.set_stylebox("grabber_area","HSlider",used)
	theme.set_stylebox("grabber_area_highlight","HSlider",used)
	var dot:=Image.create(5,16,false,Image.FORMAT_RGBA8);dot.fill(TEXT)
	knob=ImageTexture.create_from_image(dot)
	for id in ["grabber","grabber_highlight","grabber_disabled"]:theme.set_icon(id,"HSlider",knob)
	var bar:=Look.box(Color(1,1,1,.05),0);bar.content_margin_left=2;bar.content_margin_right=2
	theme.set_stylebox("scroll","VScrollBar",bar)
	for id in ["grabber","grabber_highlight","grabber_pressed"]:theme.set_stylebox(id,"VScrollBar",Look.box(Color(1,1,1,.26 if id=="grabber" else .5),0))
	shot=TextureRect.new()
	shot.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;shot.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	shot.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS;shot.mouse_filter=MOUSE_FILTER_IGNORE
	get_parent().add_child(shot);get_parent().move_child(shot,get_index())
	shot.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	game.session.stage_changed.connect(sync_stage)
	game.session.lobby_changed.connect(refresh_lobby)
	game.session.closed.connect(func(reason):
		game.return_home()
		home(reason))

func panel(kind:String,dark:bool=true)->void:
	if screen=="settings":game.sound.audition.stop()
	last=screen;screen=kind
	binding="";rotating=false;note=null;load_meter=null;roster=null;tally=null
	online_label=null;code_label=null;online_button=null;online_copy=null;lan_label=null
	detail_title=null;detail_text=null;detail_cost=null;samples=null
	controls.clear()
	for child in get_children():
		remove_child(child)
		child.queue_free()
	visible=kind!=""
	shot.visible=visible and game.session.stage!="field" and !game.benchmark
	shot.texture=Atlas.photo(int(R.winter(game.session.rules))) if kind=="loading" and game.session.active else TITLE
	mouse_filter=Control.MOUSE_FILTER_STOP if visible else Control.MOUSE_FILTER_IGNORE
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if visible or game.probing else Input.MOUSE_MODE_CAPTURED
	game.on_menu(kind)
	if !visible:return
	backdrop([[0.,.95],[.34,.84],[.62,.2],[1.,.12]] if !dark else [[0.,.955],[1.,.9]],Vector2.RIGHT)
	if !dark:backdrop([[0.,.62],[.16,0.],[.8,0.],[1.,.7]],Vector2.DOWN)
	# A new screen eases in. Redrawing the same one after a click does not.
	if last!=screen:
		if fade:fade.kill()
		modulate.a=0
		fade=create_tween()
		fade.tween_property(self,"modulate:a",1.,.16)

func backdrop(stops:Array,to:Vector2)->void:
	var bg:=TextureRect.new()
	var tex:=GradientTexture2D.new();var grad:=Gradient.new()
	grad.offsets=PackedFloat32Array(stops.map(func(s):return s[0]))
	grad.colors=PackedColorArray(stops.map(func(s):return Color(.026,.034,.03,s[1])))
	tex.gradient=grad;tex.width=512 if to.x>0 else 4;tex.height=512 if to.y>0 else 4;tex.fill_to=to
	bg.texture=tex;bg.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;bg.mouse_filter=MOUSE_FILTER_IGNORE
	add_child(bg);bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)

func stack(parent:Node,w:float=0,gap:int=9)->VBoxContainer:
	var result:=VBoxContainer.new()
	result.custom_minimum_size.x=w
	result.add_theme_constant_override("separation",gap)
	parent.add_child(result)
	return result
func row(parent:Node,gap:int=12)->HBoxContainer:
	var b:=HBoxContainer.new()
	b.add_theme_constant_override("separation",gap)
	parent.add_child(b)
	return b
func fill(node:Control)->Control:
	node.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	return node
func space(parent:Node,h:float)->void:
	var gap:=Control.new();gap.custom_minimum_size.y=h;parent.add_child(gap)
func text(parent:Node,value:String,px:int=16,col:Color=TEXT,face:Font=null)->Label:
	var l:=Label.new()
	l.material=Look.crisp
	l.text=value
	l.add_theme_font_size_override("font_size",px)
	l.add_theme_color_override("font_color",col)
	if face:l.add_theme_font_override("font",face)
	parent.add_child(l)
	return l
func caption(parent:Node,value:String,col:Color=DIM)->Label:return text(parent,Look.caps(value),15,col,Look.HEAD)
func flow(l:Label)->Label:
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	return l
func paint(b:Button,styles:Dictionary,inks:Dictionary)->void:
	b.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
	for id in styles:b.add_theme_stylebox_override(id,styles[id])
	for id in inks:b.add_theme_color_override("font_color" if id=="normal" else "font_"+id+"_color",inks[id])
func btn(parent:Node,value:String,callback:Callable,primary:bool=false,h:int=44,click:bool=true)->Button:
	var b:=Button.new()
	b.material=Look.crisp
	b.text=Look.caps(value)
	b.custom_minimum_size.y=h
	b.focus_mode=Control.FOCUS_NONE
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font",Look.HEAD)
	b.add_theme_font_size_override("font_size",19)
	if primary:paint(b,{"normal":Look.box(ACCENT,26),"hover":Look.box(Color("e4f89b"),26),"pressed":Look.box(Color("a9bf53"),26),"disabled":Look.box(Color(ACCENT,.3),26)},{"normal":INK,"hover":INK,"pressed":INK,"disabled":INK})
	else:paint(b,{"normal":Look.box(Color(1,1,1,.075),20),"hover":Look.box(Color(1,1,1,.17),20),"pressed":Look.box(Color(1,1,1,.06),20),"disabled":Look.box(Color(1,1,1,.03),20)},{"normal":TEXT,"hover":TEXT,"pressed":ACCENT,"disabled":DIM})
	b.mouse_entered.connect(func():game.sound.ui("hover"))
	b.pressed.connect(func():
		if click:game.sound.ui("back" if value in ["Back","Cancel","Leave"] else "confirm" if primary else "click")
		callback.call())
	parent.add_child(b)
	return b
# Large plain words with a bar that lights under the pointer.
func entry(parent:Node,value:String,callback:Callable,on:bool=false,px:int=34,h:int=54)->Button:
	var b:=btn(parent,value,callback,false,h)
	b.alignment=HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size",px)
	var idle:=Look.box(Color(ACCENT,.1) if on else Color.TRANSPARENT,18,ACCENT if on else Look.FAINT,3 if on else 2)
	var lit:=Look.box(Color(1,1,1,.07),22,ACCENT,3)
	paint(b,{"normal":idle,"hover":lit,"pressed":lit},{"normal":TEXT if on else Color("cfd4d0"),"hover":TEXT,"pressed":ACCENT})
	return b
func edit(parent:Node,value:String,placeholder:String,max_len:int=32)->LineEdit:
	var b:=LineEdit.new()
	b.material=Look.crisp
	b.text=value;b.placeholder_text=placeholder;b.max_length=max_len
	b.custom_minimum_size.y=42
	parent.add_child(b)
	return b
func pick(parent:Node,choices:Array,index:int,callback:Callable,w:int=236)->Stepper:
	var b:=Stepper.new()
	b.setup(choices,index,w)
	b.touched.connect(func():game.sound.ui("click"))
	b.item_selected.connect(callback)
	parent.add_child(b)
	return b
func center_stack(width:float=800,gap:int=10)->VBoxContainer:
	var holder:=CenterContainer.new()
	add_child(holder);holder.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	return stack(holder,width,gap)
func side_stack(width:float,gap:int=11)->VBoxContainer:
	var holder:=CenterContainer.new()
	add_child(holder)
	holder.anchor_left=EDGE;holder.anchor_right=EDGE;holder.anchor_bottom=1
	holder.offset_right=width
	return stack(holder,width,gap)
func region(top:float,bottom:float)->Control:
	var c:=Control.new()
	c.mouse_filter=MOUSE_FILTER_IGNORE
	add_child(c)
	c.anchor_left=EDGE;c.anchor_right=1.-EDGE
	c.anchor_top=0. if top>=0 else 1.;c.anchor_bottom=1. if bottom<=0 else 0.
	c.offset_top=top;c.offset_bottom=bottom
	return c
func inside(c:Control,box:Container)->Container:
	c.add_child(box);box.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	return box
# Room for a screen between the top bar and the row of actions.
func body(gap:int=44)->HBoxContainer:
	var h:=HBoxContainer.new()
	h.add_theme_constant_override("separation",gap)
	h.mouse_filter=MOUSE_FILTER_IGNORE
	return inside(region(112,-104),h)
func actions()->HBoxContainer:
	var line:=ColorRect.new();line.color=Look.FAINT;line.mouse_filter=MOUSE_FILTER_IGNORE
	inside_line(region(-84,-83),line)
	var h:=HBoxContainer.new()
	h.add_theme_constant_override("separation",10)
	h.mouse_filter=MOUSE_FILTER_IGNORE
	return inside(region(-68,-22),h)
func inside_line(c:Control,line:Control)->void:
	c.add_child(line);line.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
func scroll(parent:Control,w:int,h:int,gap:int=2)->VBoxContainer:
	var sc:=ScrollContainer.new()
	sc.custom_minimum_size=Vector2(w,h)
	sc.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(sc)
	var inner:=stack(sc,0,gap);fill(inner)
	return inner
func heading(parent:Node,small:String,title:String,px:int=52)->void:
	var v:=stack(parent,0,-4)
	if small:caption(v,small,ACCENT)
	text(v,Look.caps(title),px,TEXT,Look.BOLD)
func alert(parent:Control)->void:
	note=flow(text(parent,"",15,Look.WARN))
	note.custom_minimum_size.y=25
func show_note(value:String)->void:
	if is_instance_valid(note):note.text=value
	else:game.hud.say(value)
func identity(parent:Control)->void:
	caption(parent,"Call sign")
	callbox=edit(parent,cfg.values.name,"Choose a name",16)
	callbox.text_changed.connect(func(t):cfg.values.name=t)

# Play, loadout, maps and settings share one bar. Moving on keeps what was chosen.
func top_bar(active:String,label:String="")->void:
	var h:=HBoxContainer.new()
	h.add_theme_constant_override("separation",8)
	inside(region(26,74),h)
	if label:text(h,label.to_upper(),25,TEXT,Look.BOLD)
	if label.is_empty():
		var badge:=TextureRect.new()
		badge.texture=preload("res://assets/mark.svg");badge.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		badge.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		badge.custom_minimum_size=Vector2(34,34);h.add_child(badge)
		h.add_child(Control.new())
		for pair in [["home","Home",home],["loadout","Loadouts",open_loadout],["maps","Map",open_maps],["settings","Settings",open_settings]]:
			var b:=btn(h,pair[1],go.bind(pair[2]) if active!=pair[0] else func():pass)
			b.add_theme_font_size_override("font_size",21)
			var on:bool=active==pair[0]
			paint(b,{"normal":Look.box(Color.TRANSPARENT,14,ACCENT if on else Color.TRANSPARENT,0,3),"hover":Look.box(Color(1,1,1,.05),14,ACCENT if on else Color(1,1,1,.35),0,3),"pressed":Look.box(Color.TRANSPARENT,14,ACCENT,0,3)},{"normal":TEXT if on else DIM,"hover":TEXT,"pressed":TEXT})
	fill(text(h,"",10))
	var who:=text(h,str(cfg.values.name).to_upper(),19,TEXT,Look.HEAD)
	who.tooltip_text="Your call sign";who.mouse_filter=MOUSE_FILTER_PASS
func go(next:Callable)->void:
	if screen=="loadout":game.choose(preview_gear)
	if screen=="settings":
		accept_settings()
		if screen=="confirm":return
	next.call()

# The bar of tabs only shows outside a room, where every tab leads back home.
func origin()->String:return screen if screen in ["paused","lobby"] else "home"

func home(reason:String="")->void:
	editing=false;greeted=false
	panel("home",false)
	var name_box:=stack(region(64,300),0,-10)
	name_box.set_anchors_and_offsets_preset(PRESET_FULL_RECT);name_box.mouse_filter=MOUSE_FILTER_IGNORE
	text(name_box,"GHILLIE HUNT",148,TEXT,Look.BOLD)
	var mils:=Control.new();mils.custom_minimum_size=Vector2(0,26);mils.mouse_filter=MOUSE_FILTER_IGNORE
	name_box.add_child(mils)
	# The scale of a scope, with the point of aim in the accent colour.
	mils.draw.connect(func():
		mils.draw_rect(Rect2(4,12,660,2),Color(1,1,1,.5))
		for i in 41:
			var tall:=9. if i%10==0 else 6. if i%5==0 else 3.
			mils.draw_rect(Rect2(3+i*16.5,13-tall,2,tall*2.),ACCENT if i==20 else Color(1,1,1,.6)))
	space(name_box,30)
	text(name_box,"Find them before they find you.",22,Color("d5dad5"))
	var side:=region(-452,-92)
	var list:=stack(side,380,2)
	list.anchor_top=1;list.anchor_bottom=1;list.grow_vertical=Control.GROW_DIRECTION_BEGIN
	for v in [["Host match",host_menu,"Open a room for 2 to 16 friends."],["Join match",join_menu,"Enter a friend's room code, or look on your own network."],["Loadouts",open_loadout,"Pick the suit, rifle and attachments you start with."],["Map",open_maps,"See the field in summer and in snow."],["How to play",open_help,"The hunt, your tools and the keys, on one page."],["Settings",open_settings,"Picture, sound, controls and camera."],["Quit",game.quit_game,"Leave the game."]]:
		var b:=entry(list,v[0],v[1],false,34,48)
		b.mouse_entered.connect(func():about.text=v[2])
		b.mouse_exited.connect(func():about.text="")
	var foot:=HBoxContainer.new();foot.add_theme_constant_override("separation",24)
	inside(region(-52,-24),foot)
	about=fill(text(foot,"",17,Color("d5dad5")))
	caption(foot,str(cfg.values.name))
	caption(foot,"Version "+str(ProjectSettings.get_setting("application/config/version")))
	if reason:
		var why:=stack(region(300,360),0);why.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		alert(why);note.text=reason
func online()->void:home()

func browser()->void:
	panel("browse",false)
	top_bar("home")
	var c:=side_stack(560)
	heading(c,"Local network","Local servers")
	text(c,"Matches on your network with LAN listing turned on appear here.",16,DIM)
	roster=scroll(c,560,330)
	game.discovery.listen()
	var a:=actions()
	btn(a,"Back",home)
	btn(a,"Join by address",join_menu,true)
	refresh_servers()
func refresh_servers()->void:
	if screen!="browse":return
	for n in roster.get_children():n.queue_free()
	if game.discovery.found.is_empty():caption(roster,"Searching…")
	for addr in game.discovery.found:
		var data:Dictionary=game.discovery.found[addr]
		var b:=entry(roster,str(data.title),choose_server.bind(data),false,23,50)
		b.tooltip_text=addr
		var info:=caption(b,"%s players"%data.count)
		info.set_anchors_and_offsets_preset(PRESET_CENTER_RIGHT)
		info.grow_horizontal=Control.GROW_DIRECTION_BEGIN;info.position.x-=16
func choose_server(data:Dictionary)->void:
	# A remembered room code would otherwise take the place of the address.
	cfg.values.room="";cfg.values.ip=data.ip;cfg.values.port=data.port
	join_menu()

const Room=preload("res://scripts/networking/room.gd")
var opening:=false
var step:Label
var code_label:Label
# The connection delay beside each name in the lobby.
var delays:Dictionary={}
var delay_wait:float=0
func join_menu()->void:
	panel("join",false)
	top_bar("home")
	var c:=side_stack(460,8)
	heading(c,"","Join match")
	text(c,"Enter the room code from your friend's lobby.",16,DIM)
	space(c,8)
	identity(c)
	space(c,4)
	caption(c,"Room code or address")
	var last:String=cfg.values.room if !cfg.values.room.is_empty() else "" if cfg.values.ip=="127.0.0.1" else cfg.values.ip+":"+str(cfg.values.port)
	var ip:=edit(c,last,"ABCD-EFGH",170)
	space(c,4)
	caption(c,"Password")
	var password:=edit(c,"","Only if the room has one");password.secret=true
	alert(c)
	var a:=actions()
	btn(a,"Back",home)
	btn(a,"Local servers",browser)
	btn(a,"Connect",func():
		var endpoint:=ip.text.strip_edges()
		var secret:String=Room.tidy(endpoint)
		if !secret.is_empty():
			cfg.values.room=Room.pretty(secret);cfg.save()
			game.session.returning=0
			game.session.seek(secret,cfg.values.name,password.text,cfg.kit())
			game.room.seek(secret)
			return
		var number:int=game.session.PORT
		if endpoint.count(":")==1:
			number=endpoint.get_slice(":",1).to_int()
			endpoint=endpoint.get_slice(":",0)
		if endpoint.is_empty() or number<1024 or number>65535:show_note("Enter a room code like ABCD-EFGH, or an address like 203.0.113.5:29836.");return
		if !endpoint.contains(".") and !endpoint.contains(":") and endpoint!="localhost":show_note("That is not a complete room code. It has 8 letters and digits.");return
		cfg.values.room="";cfg.values.ip=endpoint;cfg.values.port=number;cfg.save()
		game.session.port=number
		if game.session.join_server(endpoint,cfg.values.name,password.text,cfg.kit())!=OK:show_note("Could not start the connection."),true)

func host_menu()->void:
	panel("host")
	top_bar("home" if !editing else "","" if !editing else "Match rules")
	var columns:=body(56)
	var a:=stack(columns,330,5)
	heading(a,"","Host match" if !editing else "Match rules")
	# The mode the game is made for comes first.
	for i in [6,0,1,2,3,4,5]:
		entry(a,R.MODES[i],func():
			rules.mode=i;rules.limit=R.LIMITS[i];rules.respawn=R.RESPAWN[i]
			host_menu(),rules.mode==i,23,38)
	space(a,4)
	var tip:=flow(text(a,R.HINT[rules.mode],16,DIM))
	tip.custom_minimum_size=Vector2(330,48)
	caption(a,R.MAPS[R.MAP]+"   ·   season")
	pick(a,R.SEASONS,rules.season,func(i):rules.season=i;host_menu(),330)
	btn(a,"View the map",open_maps.bind("host"),false,38)
	var m:=stack(columns,270,8)
	space(m,66)
	if !editing:
		identity(m)
		space(m,2)
	caption(m,"Password")
	var pw:=edit(m,code,"Empty for an open room");pw.secret=true
	pw.text_changed.connect(func(t):code=t)
	var port:LineEdit
	if !editing:
		space(m,2)
		caption(m,"UDP port")
		port=edit(m,str(cfg.values.port),"UDP port",5)
		port.text_changed.connect(func(t):if t.to_int()>=1024 and t.to_int()<=65535:cfg.values.port=t.to_int())
		space(m,2)
		var net_label:=caption(m,"Open to friends online")
		net_label.mouse_filter=Control.MOUSE_FILTER_STOP
		net_label.tooltip_text="Gives your room a code. Google, Cloudflare and ntfy.sh help the PCs find each other and see their internet addresses, but not your match."
		pick(m,["Off","On"],int(cfg.values.online),func(i):cfg.values.online=i==1,270)
		flow(text(m,"Share the code only with people you trust. Players can see each other's internet address.",14,DIM))
	else:flow(text(m,"Applies at once. Everyone has to ready up again, and a new map or field size loads for all.",14,DIM))
	space(m,2)
	caption(m,"Warm-up")
	pick(m,["Off","On"],int(rules.warmup),func(i):rules.warmup=i==1,270)
	flow(text(m,"Practice on the map while people join.",14,DIM))
	alert(m)
	var b:=scroll(columns,480,0);fill(b.get_parent())
	var fields:Array=[["max",2,16,1],["minutes",1,60,1],["size",R.diameters()],["radar",["Off","Objectives","Own team"]],["switch",["Anywhere","At spawn","Out of combat"]]]
	if rules.mode in [0,1,2,3,6]:fields.insert(1,["limit",1,500,1])
	if rules.mode==1:fields.append_array([["rotate",0,180,15],["capture",1,8,1]])
	if rules.mode==3:fields.append(["return",5,45,5])
	if rules.mode==4:fields.append_array([["infected",1,15,1],["infect_speed",.7,1.8,.05],["infect_hp",1,5,1],["infect_gun",["Loadout","Alder","Merlin","Cairn"]]])
	if rules.mode==5:fields.append_array([["br_team",null],["br_gun",["Loadout","Alder","Merlin","Cairn"]],["shrink",25,100,5]])
	else:fields.append_array([["respawn",1,30,.5],["protect",0,6,.5]])
	if rules.mode in [1,2,3,5]:fields.append(["team_size",1,8,1])
	fields.append_array([["weather",R.weathers(rules)],["hour",0,24,1],["cycle",0,1440,5],["public",null]])
	caption(b,"Match rules",ACCENT)
	for field in fields:option(b,field,rules)
	space(b,12)
	caption(b,"Fieldcraft",ACCENT)
	for field in [["restless",0,90,5],["signs",null],["wind",["Off","Light","Full"]],["glint",null]]:option(b,field,rules)
	space(b,12)
	caption(b,"Movement and ballistics",ACCENT)
	for field in [["hopping",null],["stamina",0,30,.1],["accel",8,110,2],["brake",8,110,2],["drag",1,14,1],["air",1,24,1],["slide_time",.25,1.25,.05],["slide_drag",.5,2.5,.1],["speed",.6,1.7,.05],["drop",0,3,.1],["mag",0,12,1],["tracers",null],["ragtime",1,24,1],["ragmax",1,16,1],["rate",10,60,5]]:option(b,field,rules)
	var line:=actions()
	if editing:
		btn(line,"Back",leave_rules)
		btn(line,"Apply",func():
			keep_rules()
			game.session.passcode=code
			editing=false
			game.session.set_rules(rules)
			if screen=="host":lobby(),true)
		return
	btn(line,"Back",home)
	btn(line,"Default rules",func():rules=R.DEFAULT.duplicate();host_menu())
	btn(line,"Create lobby",func():
		game.session.port=port.text.to_int()
		if game.session.port<1024 or game.session.port>65535:show_note("Choose a UDP port from 1024 to 65535.");return
		cfg.values.port=game.session.port;keep_rules()
		if opening:return
		if cfg.values.online:
			opening=true
			show_note("Checking your connection…")
			await game.room.probe(game.session.port)
			opening=false
			if screen!="host" or game.session.active:return
		var err=game.session.host(cfg.values.name,code,rules,cfg.kit())
		if err!=OK:show_note("This port is busy. Choose another port.")
		elif cfg.values.online:game.open_online(),true)

# Only what differs from the defaults is saved, so improved defaults still arrive.
func keep_rules()->void:
	cfg.house={}
	for id in R.DEFAULT:
		if rules.get(id)!=R.DEFAULT[id]:cfg.house[id]=rules[id]
	cfg.save()

func open_help()->void:
	from_page=origin()
	panel("help")
	top_bar("","How to play")
	var cols:=body(48)
	var key:=func(id:String)->String:return cfg.key_title(id)
	var pages:=[
		["The hunt",[["Your contract","Top right is the one hunter you are after, with a rough direction and distance now and then. Tagging them is worth 3 points, anyone else 1. Somebody holds a contract on you too."],["One shot is enough","You are back after %d seconds, and told from how far the shot came."%int(R.RESPAWN[6])],["Shoot, then move","Crows gather over anyone who fires and stays."],["Don't settle in","After a minute in one place your hunter gets reports more often. So does everyone in the last two minutes."],["Ties","Go to overtime. Taking the lead wins it."]]],
		["Staying hidden",[["Exposure","Shows how visible you are, and why. Shade, tall grass, trunks and a low body help. Moving gives you away."],["Noise","Bottom left is how far your steps carry. Crouch to be quiet, crawl to be silent."],["Signs","Grass stays bent for a while where somebody walked, and startled birds fly up."],["Your suit","Hold %s in a match to change it. Match the ground you will lie on."%key.call("ghillie")]]],
		["Your tools",[["Scope","%s to aim, mouse wheel to zoom, %s to hold your breath."%[key.call("aim"),key.call("breath")]],["Distance","%s raises the binoculars, and %s then measures. Set the scope to it with %s and %s."%[key.call("glass"),key.call("fire"),key.call("zero_up"),key.call("zero_down")]],["Wind","Pushes long shots sideways, the same way the grass leans."],["Steady aim","Lie down or rest the rifle on a wall, sill or log."],["Stone","%s throws one, to make a noise somewhere else."%key.call("throw")],["Mark","%s shows a spot to your team while you use the binoculars."%key.call("mark")]]]]
	for p in pages:
		var c:=fill(stack(cols,0,10))
		heading(c,"",p[0],36)
		for item in p[1]:
			var v:=stack(c,0,1)
			caption(v,item[0],ACCENT)
			flow(text(v,item[1],16,TEXT)).custom_minimum_size.x=260
	var k:=stack(cols,250,5)
	heading(k,"","Keys",36)
	for pair in [["Sprint","sprint"],["Crouch","crouch"],["Lie down","prone"],["Jump","jump"],["Slide","slide"],["Reload","reload"],["Map","map"],["Scores","scores"],["Camera","camera"],["Ready","ready"],["Lobby","lobby"]]:
		var line:=row(k)
		fill(text(line,pair[0],16,DIM));text(line,cfg.key_title(pair[1]),16,TEXT,Look.HEAD)
	btn(actions(),"Back",return_page,true)

func edit_rules()->void:
	editing=true
	rules=game.session.rules.duplicate(true)
	code=game.session.passcode
	host_menu()
func leave_rules()->void:
	editing=false;lobby()

# Opened from the bar, or from the page that edits the rules. Those rules stay as
# they are until a map is chosen, and an open room changes only with Apply.
var viewed_season:=0
func open_maps(from:String="home")->void:
	maps_from=from
	viewed_season=int(R.winter(rules))
	maps()
func maps()->void:
	panel("maps")
	top_bar("maps","" if maps_from=="home" else "Map")
	var cols:=body(32)
	var list:=scroll(cols,206,0,8)
	for i in R.SEASONS.size():card(list,i)
	var main:=fill(stack(cols,0,10))
	heading(main,"",R.place({"season":viewed_season}))
	image(main,Atlas.photo(viewed_season)).size_flags_vertical=Control.SIZE_EXPAND_FILL
	var about:=flow(text(main,Atlas.about(viewed_season),18,TEXT))
	about.custom_minimum_size=Vector2(400,76)
	var side:=stack(cols,300,7)
	caption(side,"Layout   ·   north is up",ACCENT)
	var plan:=image(side,Atlas.layout(viewed_season))
	plan.custom_minimum_size=Vector2(300,300)
	if plan.texture:plan.draw.connect(func():
		for t in [1,2]:
			var at:Vector2=(R.bases({"map":R.MAP,"size":0})[t]/R.SIZES[0]*.5+Vector2.ONE*.5)*plan.size
			plan.draw_rect(Rect2(at-Vector2(6,6),Vector2(12,12)),R.COLORS[t],false,2.5))
	space(side,2)
	var key:=GridContainer.new();key.columns=2
	key.add_theme_constant_override("h_separation",16);key.add_theme_constant_override("v_separation",3)
	side.add_child(key)
	for pair in [["Woods",Radar.GROVE_SNOW if viewed_season else Radar.GROVE],["Paths",Radar.PATH],["Water",Radar.WATER],["Buildings",Radar.HUT],["Border",Radar.BORDER],["Blue start",R.COLORS[1]],["Amber start",R.COLORS[2]]]+[["Towers",Radar.LOOKOUT],["Flowers",Radar.BLOOM]]:
		var line:=row(key,9);line.custom_minimum_size.x=142
		var chip:=Panel.new();chip.custom_minimum_size=Vector2(14,14);chip.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		var base:bool=pair[0].ends_with("start")
		chip.add_theme_stylebox_override("panel",Look.rim(Color.TRANSPARENT if base else pair[1],pair[1] if base else Color(1,1,1,.3),2 if base else 1,0))
		line.add_child(chip);text(line,pair[0],16)
	space(side,2)
	caption(side,"Field width")
	text(side,"   /   ".join(R.diameters()),20,TEXT,Look.HEAD)
	flow(text(side,"The host picks the size. The layout shows %s."%R.diameters()[0],14,DIM)).custom_minimum_size.x=300
	var a:=actions()
	btn(a,"Back",leave_maps)
	btn(a,("Host on " if maps_from=="home" else "Use ")+"this map",func():
		rules.season=viewed_season
		host_menu(),true)
func leave_maps()->void:
	if maps_from=="host":host_menu()
	else:home()
func image(parent:Control,tex:Texture2D)->TextureRect:
	var t:=TextureRect.new()
	t.texture=tex;t.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.mouse_filter=MOUSE_FILTER_IGNORE
	parent.add_child(t)
	return t
func card(parent:Control,i:int)->void:
	var on:=viewed_season==i
	var b:=btn(parent,"",func():viewed_season=i;maps(),false,110)
	var t:=image(b,Atlas.photo(i))
	t.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var name_bar:=PanelContainer.new()
	name_bar.add_theme_stylebox_override("panel",Look.box(Color(.02,.027,.023,.72),10,ACCENT,3 if on else 0))
	name_bar.mouse_filter=MOUSE_FILTER_IGNORE
	b.add_child(name_bar);name_bar.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	name_bar.grow_vertical=Control.GROW_DIRECTION_BEGIN
	text(name_bar,R.SEASONS[i],19,TEXT,Look.HEAD)
	var frame:=Panel.new()
	frame.add_theme_stylebox_override("panel",Look.rim(Color.TRANSPARENT,ACCENT if on else Color(1,1,1,.6),2))
	frame.mouse_filter=MOUSE_FILTER_IGNORE
	b.add_child(frame);frame.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if on:return
	frame.hide();t.modulate=Color(.72,.72,.72)
	b.mouse_entered.connect(func():frame.show();t.modulate=Color.WHITE)
	b.mouse_exited.connect(func():frame.hide();t.modulate=Color(.72,.72,.72))

const RULE_HELP={
	"limit":"The first to reach this many points wins. In Stalk your contract is worth 3 and anyone else 1.",
	"radar":"Rivals are never on the map. Own team also shows where your teammates are.",
	"restless":"After you fire, staying within 15 m of the spot for this long brings crows circling over it. You are warned first, and moving on sends them away. Waiting without firing never does. In Stalk, zero also turns off the extra reports about someone who stays in one place for a minute.",
	"signs":"Trampled grass and crawl trails for about 40 seconds, flattened hides and spent cases. The same for everyone.",
	"wind":"Wind pushes bullets sideways, more the farther they fly.",
	"glint":"A scope aimed towards the sun can flash and give its owner away.",
	"respawn":"How long a tagged hunter waits. Stalk starts at 10 seconds, every other mode at 3.",
	"tracers":"Draws a line behind every bullet, which shows where it was fired.",
	"hopping":"Hold jump to keep hopping and gain speed.",
	"stamina":"How long you can sprint before you have to catch your breath."}
const HELP={
	"master":"Everything at once.","weapons":"Shots, bolts, reloads and passing rounds.","movement":"Footsteps, brush, landings and changes of stance, yours and everyone else's.","ambience":"Wind, rain, water and wildlife.","ui":"Menu sounds, hit markers and match calls.","rifle_set":"Choose how your own rifle sounds to you.",
	"monitor":"Select the display used by the game.","display":"Play in a window or fill the selected display.",
	"resolution":"Change the size of the window. Fullscreen follows the desktop.","vsync":"Wait for the monitor to reduce tearing. This may increase input delay.",
	"cap":"Limit frame production in a match. Set zero to run uncapped.","menu_cap":"Save power in menus with a lower frame cap.",
	"brightness":"Adjust the overall lightness of the image.","preset":"Change several rendering options at once.",
	"scale":"Render the world at a percentage of native pixel dimensions. The HUD stays sharp.",
	"aa":"Reduce jagged edges. MSAA smooths geometry and TAA combines multiple frames.",
	"scope_aa":"Choose edge smoothing while using a scope. Switching methods can cause a brief pause.",
	"anis":"Sharpen textured surfaces viewed at grazing angles.","fsr":"Use spatial upscaling to reduce pixel cost. Presets set their own 3D scale.",
	"sharp":"Lower values give sharper AMD FSR reconstruction.","texture":"Change fine terrain grain and normal detail.",
	"surface":"Change fine contrast in leaf clusters, bushes and tree bark.","ao":"Shade small gaps around cover, characters and objects.",
	"ao_quality":"Increase occlusion sampling for smoother contact shading.","ao_radius":"Change how far nearby objects darken surfaces.",
	"ao_intensity":"Change the strength of contact shading.","indirect":"Use screen-space indirect lighting to bounce color from nearby surfaces.",
	"shadows":"Choose sunlight and moonlight shadow resolution.","shadow_range":"Set how far dynamic sunlight shadows reach, in meters.",
	"filter":"Smooth the edges of moving shadows.","tree_shadow":"Let trees, bushes and rocks cast dynamic shadows.",
	"grass":"Change the number of short grass tufts. Tall grass stays dense across presets.",
	"wind":"Vary how far grass and branches bend.","fog":"Add volumetric haze to the server-controlled atmosphere.",
	"cloud":"Change the fine detail in moving clouds.","rain":"Change the number of nearby rain streaks in wet matches.",
	"ssr":"Increase the ray steps for water reflections.","glow":"Soften bright highlights.",
	"blur":"Blend neighboring pixels in the direction of camera movement.","soft_focus":"Add a subtle blur to distant scenery.",
	"tonemap":"Change how bright highlights roll off.","contrast":"Increase or decrease separation between dark and light.",
	"saturation":"Change overall color strength.","exposure":"Adjust the light reaching the camera before tonemapping.",
	"grain":"Add fine animated film noise.","aberration":"Separate colors slightly toward the screen edges.",
	"vignette":"Darken the corners of the view.","fov":"Set the horizontal viewing angle in degrees.",
	"weapon_fov":"Change first-person weapon framing independently of the world.","sensitivity":"Adjust mouse turn speed.",
	"ads_sens":"Adjust scoped turn speed relative to magnification.","bob":"Change the sway of the weapon while moving.",
	"shake":"Adjust visual recoil after each shot.","camera_motion":"How much the view dips, leans and bobs with your body. It never changes your aim.","bullet_cam":"Follow your bullet in slow motion when you tag someone. The match keeps going, so press any key to skip.","hold_aim":"Hold the aim button or press it to toggle the scope.",
	"toggle_run":"Switch sprint with one press or hold the key.","palette":"Identify allies with distinct symbols in addition to color.",
	"rotate":"Turn the small map with your view. The tactical map stays north up."
}
const LABELS={"movement":"Footsteps and movement","rifle_set":"My rifle sounds","blur":"Camera motion blur","soft_focus":"Depth of field","surface":"Foliage surface detail","name":"Call sign","max":"Player limit","limit":"Win score","minutes":"Minutes","size":"Field width","radar":"Minimap shows","restless":"Crows after a shot / s • 0 off","signs":"Trails, lie-ups and spent cases","glint":"Scope glint in the sun","switch":"Suit changes","rotate":"Rotation / seconds","capture":"Hunters to hold hill","return":"Flag return / seconds","infected":"Starting infected","infect_speed":"Infected speed","infect_hp":"Infected health","infect_gun":"Infected rifle","br_team":"Team battle royale","br_gun":"Starting rifle","shrink":"Storm duration %","protect":"Protection / s","cycle":"Full cycle (min) • 0 fixed","hour":"Start hour • 24 random","hopping":"Bunny hopping","stamina":"Sprint seconds • 0 unlimited","drag":"Ground friction","brake":"Deceleration","air":"Air control","accel":"Acceleration","speed":"Bullet speed multiplier","drop":"Gravity multiplier","mag":"Magazine • 0 default","ragtime":"Ragdoll seconds","ragmax":"Ragdoll limit","rate":"Snapshots per second","public":"List game on LAN","display":"Window mode","cap":"FPS limit • 0 unlimited","menu_cap":"Menu FPS","scale":"3D scale %","aa":"Anti-aliasing","scope_aa":"Optics anti-aliasing","anis":"Anisotropic filter","fsr":"Upscaling","sharp":"FSR sharpness","texture":"Ground texture detail","ao":"Ambient occlusion","ao_quality":"SSAO quality","ao_radius":"Occlusion radius","ao_intensity":"Occlusion intensity","indirect":"Indirect light • SSIL","filter":"Soft shadow filter","grass":"Extra ground cover","fog":"Volumetric light","rain":"Rain particles","cloud":"Cloud detail","ssr":"Reflections","fov":"Horizontal FOV","weapon_fov":"Weapon FOV","ads_sens":"Scoped sensitivity","bob":"Head bob","shake":"Recoil shake","camera_motion":"Camera motion %","bullet_cam":"Bullet camera","cross":"Reticle color","cross_alpha":"Reticle opacity","hud":"HUD scale","opacity":"Map opacity","zoom":"Map zoom","palette":"Team symbols","meter":"Performance overlay","ui":"Interface"}
const SHARE=["master","movement","weapons","ambience","ui","opacity","cross_alpha","bob","shake"]
func readout(id:String,v:float)->String:
	return "%d%%"%roundi(v*100) if id in SHARE else str(roundi(v)) if is_equal_approx(v,roundf(v)) else str(snappedf(v,.0001))
func option(parent:Control,desc:Array,source:Dictionary)->void:
	var id:String=desc[0]
	var label:String=LABELS.get(id,id.capitalize())
	if source==cfg.values and id=="rotate":label="Rotate minimap"
	if source!=cfg.values and id=="wind":label="Wind on bullets"
	var holder:=PanelContainer.new()
	var idle:=Look.box(Color.TRANSPARENT,12,Color(1,1,1,.07),0,1)
	var lit:=Look.box(Color(1,1,1,.055),12,Color(1,1,1,.2),0,1)
	for s in [idle,lit]:s.content_margin_top=3;s.content_margin_bottom=4
	holder.add_theme_stylebox_override("panel",idle)
	holder.mouse_filter=MOUSE_FILTER_PASS
	if source!=cfg.values:holder.tooltip_text=RULE_HELP.get(id,"")
	holder.mouse_entered.connect(func():
		holder.add_theme_stylebox_override("panel",lit)
		describe(id,label))
	holder.mouse_exited.connect(func():holder.add_theme_stylebox_override("panel",idle))
	parent.add_child(holder)
	var line:=row(holder,12)
	line.custom_minimum_size.y=37
	line.mouse_filter=MOUSE_FILTER_PASS
	fill(text(line,label,16,TEXT))
	var value=source[id]
	if desc.size()==2 and desc[1]==null:
		controls[id]=pick(line,["Off","On"],int(value),func(i):changed(source,id,i==1))
	elif desc.size()==2:
		controls[id]=pick(line,desc[1],value,func(i):changed(source,id,i))
	else:
		var number:=text(line,"",17,TEXT,Look.small_digits)
		number.custom_minimum_size.x=58
		number.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		var slider:=HSlider.new()
		slider.min_value=desc[1];slider.max_value=desc[2];slider.step=desc[3]
		slider.value=value;slider.custom_minimum_size=Vector2(166,36)
		slider.focus_mode=Control.FOCUS_NONE
		slider.scrollable=false
		slider.mouse_filter=MOUSE_FILTER_PASS
		number.text=readout(id,slider.value)
		line.add_child(slider)
		controls[id]=slider
		slider.value_changed.connect(func(v):
			number.text=readout(id,v)
			changed(source,id,int(v) if value is int else v))
func describe(id:String,label:String)->void:
	if !is_instance_valid(detail_title):return
	var cost:String="Low"
	if id in ["ao","ssr","aa","scale","indirect","shadows","fog","scope_aa","shadow_range","preset"]:cost="High"
	elif id in ["cloud","rain","tree_shadow","ao_quality","grass","filter"]:cost="Moderate"
	detail_title.text=label.to_upper()
	detail_text.text=HELP.get(id,"")
	detail_cost.text=("PERFORMANCE COST   "+cost.to_upper()) if page in [1,2,3,4] else ""
func changed(source:Dictionary,id:String,v)->void:
	source[id]=v
	if screen!="settings":return
	if id=="preset":
		cfg.preset(v)
		settings()
	elif page in [1,2,3,4]:
		cfg.values.preset=5
		if controls.has("preset") and id!="sharp":controls.preset.select(5)
	if page==7:game.sound.volume(cfg.values)
func open_settings()->void:
	from_page=origin()
	options_before=cfg.values.duplicate(true)
	cfg.old_keys=cfg.keys.duplicate()
	page=0
	settings()
func settings()->void:
	panel("settings")
	top_bar("settings","" if from_page=="home" else "Settings")
	var cols:=body(40)
	var list:=stack(cols,204,3)
	for i in P.PANELS.size():entry(list,P.PANELS[i],select_tab.bind(i),page==i,22,44)
	pane=scroll(cols,520,0);fill(pane.get_parent())
	var side:=stack(cols,290,8)
	detail_title=text(side,P.PANELS[page].to_upper(),28,TEXT,Look.BOLD)
	detail_text=flow(text(side,"",16,DIM))
	detail_text.custom_minimum_size.x=290
	space(side,4)
	detail_cost=caption(side,"",ACCENT)
	detail_text.text=["Resolution applies to windowed play. Fullscreen uses the monitor's own mode.","FSR presets override 3D scale. The display over the game always stays sharp.","Shadows and shading between leaves.","Core grass, bushes and server weather stay the same on every preset, so nobody gains a clearer view.","Finishing touches on the picture.","View, aiming and the display over the game.","F3 shows frame rate, frame times, memory and network delay at any time.","Footsteps, brush and rifle shots are placed in the world. Headphones make them far easier to locate.","Click an input, then press the new one. Esc cancels."][page]
	if page==8:
		for id in cfg.keys:
			var h:=row(pane,6)
			fill(text(h,"    "+key_name(id)))
			var button:=btn(h,cfg.key_title(id),bind_key.bind(id),false,36)
			button.custom_minimum_size.x=150
			var wipe:=btn(h,"Clear",clear_key.bind(id),false,36)
			if id=="pause":wipe.modulate.a=0;wipe.disabled=true
	else:
		for desc in cfg.options(page):option(pane,desc,cfg.values)
		if page==7:
			space(pane,14)
			caption(pane,"Preview   "+str(K.rifles[cfg.values.gun].title),ACCENT)
			samples=row(pane,8)
			for pair in [["Shot","report"],["Bolt cycle","bolt"],["Magazine reload","reload"]]:
				fill(btn(samples,pair[0],game.sound.preview.bind(pair[1],cfg.values.gun),false,42,false))
			text(pane,"Only your own rifle changes. Other players keep their model's sound.",14,DIM)
		if page==6 and from_page=="home":
			space(pane,10)
			btn(pane,"Run 16-second benchmark",func():
				cancel_settings()
				game.begin_benchmark(),true)
	var line:=actions()
	btn(line,"Cancel",cancel_settings)
	btn(line,"Restore defaults",func():
		var before=cfg.kit()
		var builds:=range(3).map(func(i):return cfg.kit(i)[3])
		var nick=cfg.values.name
		cfg.values=P.DEFAULT.duplicate()
		cfg.values.name=nick;cfg.values.suit=before[0];cfg.values.gun=before[1];cfg.values.wrap=before[2]
		for i in 3:cfg.values["build%d"%i]=builds[i]
		cfg.keys=P.BINDINGS.duplicate();cfg.keys_apply()
		settings())
	btn(line,"Apply",accept_settings,true)
	alert(line);fill(note);note.size_flags_vertical=Control.SIZE_SHRINK_CENTER
func select_tab(i:int)->void:page=i;settings()
func bind_key(id:String)->void:
	binding=id
	note.text="Press the new input for "+key_name(id)+"   •   Esc cancels"
func clear_key(id:String)->void:cfg.rebind(id,0);settings()
func key_input(ev:InputEvent)->bool:
	if binding.is_empty():return false
	if !ev.is_pressed() or ev.is_echo():return true
	var key:=0
	if ev is InputEventKey:key=ev.physical_keycode
	elif ev is InputEventMouseButton:key=-ev.button_index
	else:return true
	if key==KEY_ESCAPE:
		binding="";note.text="Binding canceled."
	elif cfg.rebind(binding,key):
		settings()
	else:note.text="Already assigned. Press another key or Esc."
	return true
func cancel_settings()->void:
	cfg.values=options_before.duplicate(true)
	cfg.keys=cfg.old_keys.duplicate()
	cfg.keys_apply()
	game.apply_settings()
	return_page()
func accept_settings()->void:
	var did:bool=false
	for id in ["resolution","display","monitor"]:
		if options_before[id]!=cfg.values[id]:did=true
	game.apply_settings()
	if did:
		cfg.apply_display()
		panel("confirm")
		var c:=center_stack(430)
		counter=text(c,"",30,TEXT,Look.HEAD)
		timer=15.0
		btn(c,"Keep display mode",func():cfg.save();return_page(),true)
		btn(c,"Revert",revert)
	else:
		if cfg.values.vsync!=options_before.vsync:cfg.apply_display()
		cfg.save();return_page()
func revert()->void:
	cfg.values=options_before.duplicate(true);cfg.apply_display();cancel_settings()

func return_page()->void:
	match from_page:
		"paused":pause_menu()
		"lobby":lobby()
		_:home()

func open_loadout()->void:
	from_page=origin()
	preview_gear=cfg.kit()
	loadout()
# Everything picked here is kept at once. It is what you start the next match with,
# and in an open room the others see it straight away.
func equip()->void:
	game.choose(preview_gear)
	loadout()
func loadout()->void:
	panel("loadout",false)
	var view:=TextureRect.new()
	view.texture=game.stage.get_texture();view.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;view.mouse_filter=MOUSE_FILTER_IGNORE
	add_child(view);view.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	top_bar("loadout","" if from_page=="home" else "Loadouts")
	var c:=side_stack(452,7)
	var tabs:=row(c,6)
	for pair in [["Suit",false],["Rifle and attachments",true]]:
		var on:bool=rotary==pair[1]
		var b:=btn(tabs,pair[0],func():rotary=pair[1];loadout(),false,42)
		b.size_flags_stretch_ratio=1.75 if pair[1] else 1.
		fill(b)
		paint(b,{"normal":Look.box(Color(ACCENT,.12) if on else Color(1,1,1,.045),14,ACCENT,0,3 if on else 0),"hover":Look.box(Color(1,1,1,.13),14,ACCENT,0,3 if on else 0)},{"normal":TEXT if on else DIM})
	space(c,4)
	if rotary:rifle_page(c)
	else:suit_page(c)
	var a:=actions()
	btn(a,"Done",return_page,true)
	var kept:=fill(caption(a,"Saved. You start every match like this."));kept.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var tip:=caption(a,"Drag to rotate");tip.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	game.preview(preview_gear,rotary)

func suit_page(c:Control)->void:
	caption(c,"Ghillie suit   ·   "+("Strand" if K.strand(preview_gear[0]) else "Leaf"))
	text(c,K.NAMES[preview_gear[0]].to_upper(),38,TEXT,Look.BOLD)
	# Leaf suits fill the first grid and strand suits the second.
	var grids:=[]
	for j in 2:
		var grid:=GridContainer.new();grid.columns=8
		grid.add_theme_constant_override("h_separation",6);grid.add_theme_constant_override("v_separation",6)
		c.add_child(grid);grids.append(grid)
		if j==0:space(c,2)
	for i in K.ORDER:
		var b:=Swatch.new()
		b.setup(i,preview_gear[0]==i)
		b.custom_minimum_size=Vector2(51,50)
		b.tooltip_text=K.NAMES[i]
		b.pressed.connect(func():
			game.sound.ui("click")
			preview_suit(i))
		grids[int(K.strand(i))].add_child(b)
	space(c,8)
	wrap_row(c)
	space(c,6)
	caption(c,"Rifle")
	for i in K.rifles.size():rifle_entry(c,i)

func wrap_row(c:Control)->void:
	caption(c,"Rifle wrap")
	var list:=[-1,-2]+K.ORDER
	pick(c,["Match suit","No wrap"]+K.ORDER.map(func(i):return K.NAMES[i]),maxi(0,list.find(preview_gear[2])),func(i):preview_gear[2]=list[i];equip(),452)

func rifle_entry(c:Control,i:int)->void:
	var b:=entry(c,str(K.rifles[i].title).split("  ")[0],func():preview_rifle(i),preview_gear[1]==i,24,38 if rotary else 43)
	var model:=text(b,FieldRifle.PATTERN[i],15,DIM)
	model.set_anchors_and_offsets_preset(PRESET_FULL_RECT);model.offset_left=104
	model.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;model.mouse_filter=MOUSE_FILTER_IGNORE

# The slot whose part is explained under the list.
var slot:int=0
func rifle_page(c:Control)->void:
	for i in K.rifles.size():rifle_entry(c,i)
	space(c,3)
	var build:int=preview_gear[3]
	for j in Parts.SLOTS.size():
		var line:=row(c,10)
		var l:=caption(line,Parts.SLOTS[j],ACCENT if Parts.at(build,j) else DIM)
		l.custom_minimum_size.x=92;l.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		var b:=pick(line,Parts.NAMES[j],Parts.at(build,j),func(i):slot=j;fit_part(j,i),350)
		b.tooltip_text=Parts.TELL[j][Parts.at(build,j)]
		controls[Parts.SLOTS[j]]=b
	var about_part:=flow(text(c,Parts.TELL[slot][Parts.at(build,slot)],15,DIM))
	about_part.custom_minimum_size=Vector2(452,42)
	# Each bar shows this rifle, with a notch where it stands with nothing fitted.
	var bars:=VBoxContainer.new();bars.add_theme_constant_override("separation",3);c.add_child(bars)
	var w=K.rifle(preview_gear[1],build)
	var bare=K.rifles[preview_gear[1]]
	for stat in [
		["Rounds","%d"%w.capacity,w.capacity/12.,bare.capacity/12.],
		["Bullet speed","%d m/s"%roundi(w.speed),w.speed/460.,bare.speed/460.],
		["Kick","%d%%"%roundi(w.kick/.052*100.),w.kick/.085,bare.kick/.085],
		["Time to aim","%.2f s"%w.aim_time,w.aim_time/.34,bare.aim_time/.34],
		["Sway standing","%d%%"%roundi(w.sway*100.),w.sway/1.3,bare.sway/1.3],
		["Sway rested","%d%%"%roundi(w.sway*w.rested_sway*100.),w.sway*w.rested_sway/1.3,1./1.3],
		["Reload","%.1f s"%w.reload_time,w.reload_time/3.2,bare.reload_time/3.2],
		["Scares deer","%d m"%roundi(w.noise),w.noise/100.,bare.noise/100.]]:
		var line:=row(bars,10)
		var l:=caption(line,stat[0]);l.custom_minimum_size.x=112
		var bar:=Control.new();bar.custom_minimum_size.y=12;bar.mouse_filter=MOUSE_FILTER_IGNORE
		bar.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		line.add_child(fill(bar))
		bar.draw.connect(func():
			bar.draw_rect(Rect2(0,5,bar.size.x,3),Look.FAINT)
			bar.draw_rect(Rect2(0,5,bar.size.x*clampf(stat[2],0.,1.),3),ACCENT)
			bar.draw_rect(Rect2(bar.size.x*clampf(stat[3],0.,1.)-1,1,2,11),TEXT))
		var n:=text(line,stat[1],16,TEXT if is_equal_approx(stat[2],stat[3]) else ACCENT,Look.small_digits)
		n.custom_minimum_size.x=74;n.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
func fit_part(j:int,i:int)->void:preview_gear[3]=Parts.with(preview_gear[3],j,i);equip()
func preview_rifle(i:int)->void:
	preview_gear[1]=i;preview_gear[3]=cfg.kit(i)[3];equip()
func preview_suit(i:int)->void:preview_gear[0]=i;preview_gear[2]=-1;equip()

func lobby()->void:
	panel("lobby",false)
	var s=game.session
	top_bar("","Lobby")
	var h:=body()
	h.mouse_filter=MOUSE_FILTER_IGNORE
	var c:=stack(h,600,8)
	shown_rules=s.rules.hash()
	greeted=greeted or s.warm
	heading(c,("Warm-up   ·   " if s.warm else "")+R.place(s.rules),R.MODES[s.rules.mode],62)
	text(c,R.HINT[s.rules.mode],17,DIM)
	var facts:=row(c,26)
	for pair in [["Time","%d min"%s.rules.minutes],["Field","%d m"%(R.radius(s.rules)*2)],["Weather",R.weathers(s.rules)[s.rules.weather]],["Jumping","Bunny hop" if s.rules.hopping else "Single"]]:
		var v:=stack(facts,0,-3)
		caption(v,pair[0]);text(v,pair[1].to_upper(),20,TEXT,Look.HEAD)
	space(c,4)
	tally=caption(c,"",ACCENT)
	roster=scroll(c,600,150,3);roster.get_parent().size_flags_vertical=Control.SIZE_EXPAND_FILL
	online_panel(c)
	alert(c)
	note.text=waiting_note()
	note.add_theme_color_override("font_color",DIM)
	var a:=actions()
	btn(a,"Leave",leave_match)
	btn(a,"Loadouts",open_loadout)
	if s.is_host:btn(a,"Match rules",edit_rules)
	if R.teamed(s.rules):btn(a,"Switch team",func():s.ready_up(3-s.people[s.local_id].team,s.people[s.local_id].ready))
	if s.warm:
		ready_button=btn(a,"",game.ready_toggle)
		if s.is_host:start_button=btn(a,"Start match",func():
			if s.countdown>0:s.stop_count()
			elif s.here().size()<2:show_note("Waiting for another hunter to "+("join." if s.people.size()<2 else "load."))
			else:s.start())
		btn(a,"Practice   "+cfg.key_title("lobby"),resume,true)
	elif s.is_host:
		btn(a,"Start match",s.start,true)
	else:btn(a,"Ready",func():s.ready_up(s.people[s.local_id].team,!s.people[s.local_id].ready),true)
	refresh_lobby()
func waiting_note()->String:
	var s=game.session
	if s.is_host:return ("Practice while people join. " if s.warm else "")+"Only you can start the match, ready or not."
	return "Waiting for the host to start." if s.hosted() else "This server starts the match when everyone is ready."
func refresh_count()->void:
	if screen!="lobby":return
	if is_instance_valid(start_button):start_button.text="CANCEL START" if game.session.countdown>0 else "START MATCH"
	if is_instance_valid(note) and game.session.countdown<=0:note.text=waiting_note()
func refresh_lobby()->void:
	if screen!="lobby" or !roster:return
	if shown_rules!=game.session.rules.hash():
		lobby();return
	for node in roster.get_children():node.queue_free()
	delays.clear()
	var s=game.session
	tally.text="HUNTERS   %d / %d   ·   %d OF %d READY"%[s.people.size(),R.capacity(s.rules),s.people.values().filter(func(o):return o.ready).size(),s.people.size()]
	refresh_count()
	if is_instance_valid(ready_button) and s.people.has(s.local_id):ready_button.text=("NOT READY" if s.people[s.local_id].ready else "READY")+"   "+cfg.key_title("ready").to_upper()
	for id in s.people:
		var p=s.people[id]
		var shell:=PanelContainer.new()
		var tint:Color=R.COLORS[p.team] if p.team else Color(1,1,1,.35)
		shell.add_theme_stylebox_override("panel",Look.box(Color(1,1,1,.05),14,tint,3))
		roster.add_child(shell)
		var h:=row(shell)
		h.custom_minimum_size.y=28
		fill(text(h,str(p.nick).to_upper(),20,TEXT,Look.HEAD))
		var won:int=p.get("wins",0)
		if won:caption(h,"%d win%s"%[won,"" if won==1 else "s"],ACCENT)
		if id==1:caption(h,"Host")
		if p.team:caption(h,R.team(s.rules.mode,p.team),tint)
		var status:=caption(h,"Loading" if s.warm and !p.loaded else "Ready" if p.ready else "Not ready",ACCENT if p.ready else DIM)
		status.custom_minimum_size.x=74
		status.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		delays[id]=text(h,"",15,DIM,Look.small_digits)
		delays[id].custom_minimum_size.x=58
		delays[id].horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	show_delays()
func show_delays()->void:
	for id in delays:
		if !is_instance_valid(delays[id]):continue
		var p=game.session.players.get(id)
		delays[id].text="%d ms"%p.lag if p and p.lag>0 and id!=1 else ""
func pause_menu()->void:
	panel("paused",false)
	var s=game.session
	var c:=side_stack(430,6)
	heading(c,R.MODES[s.rules.mode]+"   "+R.place(s.rules),"Paused",72)
	text(c,"Practice goes on while this is open." if s.warm else "The match goes on while this is open.",16,DIM)
	space(c,14)
	entry(c,"Resume",resume)
	if s.warm:entry(c,"Lobby",lobby)
	entry(c,"Loadouts",open_loadout)
	entry(c,"How to play",open_help)
	entry(c,"Settings",open_settings)
	if s.is_host and !s.warm:entry(c,"Return everyone to lobby",s.back_lobby)
	entry(c,"Leave match",leave_match)
	space(c,14)
	online_panel(c,true)
	alert(c)
func online_panel(parent:Control,compact:bool=false)->void:
	var s=game.session
	if s.is_host and game.room.state!="off":
		code_label=text(parent,"",34 if compact else 46,TEXT,Look.BOLD)
		code_label.custom_minimum_size.y=0
		online_label=text(parent,"",15 if compact else 16,ACCENT)
		online_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var holder:Control=stack(parent,0,8) if compact else row(parent)
	if online_label:
		online_button=fill(btn(holder,"",online_action,false,38))
		online_copy=fill(btn(holder,"Copy online address",copy_online,false,38))
	lan_label=text(parent,"",14,DIM)
	fill(btn(holder,"Copy local network address" if s.is_host else "Copy room code" if !s.room_code.is_empty() else "Copy server address",copy_address,false,38))
	refresh_online()
func refresh_online()->void:
	var s=game.session
	if is_instance_valid(lan_label):
		lan_label.text=("Same Wi-Fi or network:  " if s.is_host else "Server:  ")+s.address+":"+str(s.port)
		if !s.is_host and !s.room_code.is_empty():lan_label.text="Room code:  "+Room.pretty(s.room_code)
	if !is_instance_valid(online_label):
		# The room got its code after this page was drawn.
		if screen=="lobby" and s.is_host and game.room.state!="off":lobby()
		return
	var r=game.router
	var m=game.room
	var opened:bool=r.state=="open"
	online_label.add_theme_color_override("font_color",Look.WARN if m.state=="failed" else ACCENT)
	code_label.visible=m.state=="ready"
	code_label.text=Room.pretty(m.code) if m.state=="ready" else ""
	online_button.disabled=m.state=="trying"
	online_copy.visible=m.state=="failed" and (opened or !r.public_ip.is_empty())
	match m.state:
		"trying":
			online_label.text="Getting a room code…"
			online_button.text="PLEASE WAIT"
		"ready":
			online_label.text="Room code. Friends choose Join match and type it."
			if s.passcode.is_empty():online_label.text+=" This room has no password."
			if !opened and m.outside.is_empty():online_label.text+="\nThis network hides your online address, so only people on the same network may get in."
			elif !opened and m.strict and r.state!="trying":online_label.text+="\nYour router is strict, so some friends may not get in. Forwarding UDP %d to this PC helps, or let someone else host."%s.port
			online_button.text="COPY ROOM CODE"
		"failed":
			online_label.text=m.why
			if opened:online_label.text+="\nFriends can join with your address instead:  "+r.public_ip+":"+str(r.public_port)
			elif r.state=="trying":online_label.text+="\nAsking your router to open the port instead…"
			elif r.manual:
				var where:String=" ("+r.gateway+")" if !r.gateway.is_empty() else ""
				online_label.text+="\nFriends can still join by address if you forward UDP %d to this PC (%s) in your router's settings%s."%[s.port,r.lan_ip,where]
			online_button.text="TRY AGAIN"
func online_action()->void:
	if game.room.state=="failed":
		game.room.close();game.room.host();game.router.retry()
	elif game.room.state=="ready":
		DisplayServer.clipboard_set(Room.pretty(game.room.code))
		show_note("Room code copied. Send it to your friends.")
func copy_online()->void:
	var r=game.router
	DisplayServer.clipboard_set(r.public_ip+":"+str(r.public_port if r.public_port else game.session.port))
	show_note("Online address copied. Send it to your friends.")
func copy_address()->void:
	if !game.session.room_code.is_empty():
		DisplayServer.clipboard_set(Room.pretty(game.session.room_code))
		show_note("Room code copied.");return
	DisplayServer.clipboard_set(game.session.address+":"+str(game.session.port))
	show_note("Address copied.")
func leave_match()->void:game.session.leave()
func resume()->void:panel("")
func sync_stage()->void:
	match game.session.stage:
		"lobby":game.to_lobby();lobby()
		"loading":loading()
		"connecting":
			panel("connecting",false)
			var c:=side_stack(460)
			var s=game.session
			if s.returning and game.field:game.to_lobby()
			heading(c,"Room "+Room.pretty(s.room_code) if !s.room_code.is_empty() else s.address,"Reconnecting" if s.returning else "Connecting",72)
			step=text(c,s.progress+"…",18,DIM)
			btn(actions(),"Cancel",leave_match)
		"field":
			editing=false
			if game.session.warm and !greeted:lobby()
			else:resume()
const TIPS=["Every step can be heard. Crouch to be quiet, crawl to be silent.","A snap past your ear means the shot was meant for you. Get down before you look.","Startled birds give away whoever startled them.","Working the bolt is loud up close. Cycle it from cover.","Shoot, then move. The report points straight at you.","Match your suit to the ground you will lie on.","Hold your breath before a long shot, not during it."]
func loading()->void:
	panel("loading",false)
	backdrop([[0.,.35],[.5,.1],[1.,.92]],Vector2.DOWN)
	var s=game.session
	var c:=stack(region(-216,-60),0,2)
	(c as Control).set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	heading(c,R.MODES[s.rules.mode] if s.active else "Preparing the field",R.place(s.rules) if s.active else "Ghillie Hunt",84)
	text(c,TIPS.pick_random(),20,Color("cdd3ce"))
	var line:=region(-34,-31)
	load_meter=ProgressBar.new()
	load_meter.show_percentage=false
	inside_line(line,load_meter)
func _process(dt:float)->void:
	if screen=="confirm":
		timer-=dt;counter.text="KEEP THIS DISPLAY MODE?   "+str(ceili(timer))
		if timer<=0:revert()
	if screen=="lobby" and game.session.countdown>0 and is_instance_valid(note):note.text="MATCH STARTS IN  %d"%ceili(game.session.countdown)
	delay_wait-=dt
	if screen=="lobby" and delay_wait<=0:delay_wait=.5;show_delays()
	if screen=="connecting" and is_instance_valid(step) and step.text!=game.session.progress+"…":step.text=game.session.progress+"…"
	if load_meter and game.field:load_meter.value=game.field.progress*100
func escape()->void:
	if screen!="":game.sound.ui("back")
	match screen:
		"settings":cancel_settings()
		"loadout","help":return_page()
		"maps":leave_maps()
		"confirm":revert()
		"paused":resume()
		"connecting":leave_match()
		"lobby":
			if game.session.warm:resume()
			else:leave_match()
		"join","online","browse":home()
		"host":
			if editing:leave_rules()
			else:home()
		"":pause_menu()
static func key_name(id:String)->String:
	return {"glass":"Binoculars","mark":"Mark for team","throw":"Throw stone","zero_up":"Zero farther","zero_down":"Zero closer"}.get(id,id.capitalize())
