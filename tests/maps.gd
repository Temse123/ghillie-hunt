extends SceneTree
# The Maps tab: every map has its card, picture and text, hosting from it picks
# the map, and looking at maps from the rules page changes neither rules nor room.
# Options after --: --port=31985 --size=1280x720 --out=folder (pictures, in a window)
const Atlas=preload("res://resources/atlas.gd")
var g
var bad:=0
var checks:=0
func _initialize()->void:run.call_deferred()
func arg(id:String,other:String)->String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"+id+"="):return a.get_slice("=",1)
	return other
func check(ok:bool,what:String)->void:
	checks+=1
	if !ok:bad+=1;printerr("FAIL  ",what)
func snap(id:String)->void:
	for i in 24:await process_frame
	if DisplayServer.get_name()=="headless" or !arg("out",""):return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%d-maps%d-%s.png"%[arg("out",""),root.size.y,1,id])
func words()->Array:
	return g.menu.find_children("*","Label",true,false).map(func(l):return l.text)+g.menu.find_children("*","Button",true,false).map(func(b):return b.text)
func press(label:String)->void:
	for b in g.menu.find_children("*","Button",true,false):
		if b.text==label:
			b.pressed.emit()
			return
	check(false,"button "+label)
func cards()->Array:
	return g.menu.find_children("*","Button",true,false).filter(func(b):return b.text.is_empty() and b.custom_minimum_size.y==110)
func fits()->bool:
	var view:Rect2=root.get_visible_rect().grow(1)
	for c in g.menu.find_children("*","Control",true,false):
		var scrolled:=false
		var up:Node=c.get_parent()
		while up and up!=g.menu:
			scrolled=scrolled or up is ScrollContainer
			up=up.get_parent()
		if c.is_visible_in_tree() and !scrolled and !view.encloses(c.get_global_rect()):
			print("OUTSIDE ",c," ",c.get_global_rect())
			return false
	return true
func run()->void:
	g=load("res://scenes/range.tscn").instantiate()
	root.add_child(g)
	g.set_process_input(false)
	while !g.menu or g.menu.screen!="home":await process_frame
	var R=g.R
	var m=g.menu
	var kept:Dictionary=g.cfg.values.duplicate(true)
	if arg("size",""):
		var s:PackedStringArray=arg("size","").split("x")
		root.borderless=true;root.size=Vector2i(int(s[0]),int(s[1]))
		root.position=DisplayServer.screen_get_position(root.current_screen)
	check(R.MAPS=={3:"Map#4"} and R.complete({"map":0}).map==3,"one map, and old rules lead to it")
	check(["HOST MATCH","JOIN MATCH","LOADOUT","MAP","SETTINGS","QUIT"].all(func(t):return words().has(t)),"main menu")
	var began:=Time.get_ticks_usec()
	for i in 3:await process_frame
	check(g.field==null and root.disable_3d,"no map behind the menu")
	press("MAP")
	print("Maps opened in ",(Time.get_ticks_usec()-began)/1000," ms")
	check(m.screen=="maps" and cards().size()==2,"one card for each season")
	for i in 2:
		cards()[i].pressed.emit();await process_frame
		check(m.viewed_season==i and words().has(R.place({"season":i})),"shows "+R.SEASONS[i])
		check(!Atlas.about(i).is_empty() and words().has(Atlas.about(i)),"text")
		check(Atlas.photo(i)!=null and Atlas.layout(i)!=null and Atlas.photo(i).get_image().has_mipmaps(),"pictures")
		await snap("map%d"%i)
		check(fits(),"fits the screen")
	check(Atlas.photo(9)==null and Atlas.about(9)=="" and Atlas.about(-1)=="","missing entries are empty")
	m.escape()
	check(m.screen=="home","Escape goes home")
	for i in [1,0]:
		m.open_maps()
		cards()[i].pressed.emit()
		press("HOST ON THIS MAP")
		check(m.screen=="host" and m.rules.season==i,"host page has "+R.SEASONS[i])
	await snap("host")
	check(fits(),"host page fits")
	# From the host page the rules survive both ways back.
	m.rules.minutes=23;m.code="pass"
	press("VIEW THE MAP")
	await snap("fromhost")
	cards()[1].pressed.emit()
	press("BACK")
	check(m.screen=="host" and m.rules.season==0 and m.rules.minutes==23 and m.code=="pass","Back keeps the rules")
	press("VIEW THE MAP");cards()[1].pressed.emit();press("USE THIS MAP")
	check(m.screen=="host" and m.rules.season==1 and m.rules.minutes==23,"Use this map keeps the other rules")
	# The other tabs still show the bar after the Maps tab.
	m.home();press("MAP");press("LOADOUT")
	check(m.screen=="loadout" and words().has("MAP"),"Loadout after Maps")
	press("MAP");press("SETTINGS")
	check(m.screen=="settings" and words().has("MAP"),"Settings after Maps")
	press("MAP");m.escape()
	check(m.screen=="home","home again")
	# An open room stays as it is until Apply.
	m.code=""
	g.session.port=int(arg("port","31985"))
	check(g.session.host("Scout","",R.DEFAULT.merged({"warmup":false},true),g.cfg.kit(),false,true)==OK,"room opens")
	await process_frame
	var before:int=g.session.rules.hash()
	m.edit_rules();m.rules.minutes=31
	press("VIEW THE MAP")
	check(!words().has("HOME"),"no tabs inside a room")
	cards()[1].pressed.emit();press("USE THIS MAP")
	check(m.screen=="host" and m.editing and m.rules.season==1 and m.rules.minutes==31,"rules page is back")
	check(g.session.active and g.session.stage=="lobby" and g.session.rules.hash()==before,"room untouched")
	press("APPLY")
	check(g.session.rules.season==1 and g.session.rules.minutes==31 and m.screen=="lobby","Apply changes the map")
	check(words().any(func(w):return w.contains("Map#4 Snow")),"lobby shows the name")
	await snap("lobby")
	m.edit_rules();press("VIEW THE MAP");m.escape();m.escape()
	check(m.screen=="lobby" and g.session.active,"Escape twice returns to the lobby")
	# Names on the loading screen, tactical map, scoreboard and pause page.
	if arg("out",""):
		g.session.start()
		while g.session.stage!="loading":await process_frame
		await snap("loading")
		while g.session.stage!="field":await process_frame
		g.tactical=true
		await snap("tactical")
		g.tactical=false
		g.session.match_state.phase="over";g.session.match_state.left=9.
		await snap("result")
		m.pause_menu()
		await snap("pause")
	g.session.leave()
	for i in 8:await process_frame
	# The same from the lobby panel while people practise.
	g.session.port+=1
	check(g.session.host("Scout","",R.DEFAULT.duplicate(),g.cfg.kit(),false,true)==OK,"practice room opens")
	while g.session.stage!="field":await process_frame
	m.lobby();before=g.session.rules.hash()
	m.edit_rules();press("VIEW THE MAP");cards()[1].pressed.emit()
	for i in 20:await process_frame
	check(m.screen=="maps" and g.session.warm and g.session.stage=="field" and g.session.rules.hash()==before,"practice goes on behind the maps")
	m.escape();m.escape()
	check(m.screen=="lobby" and g.session.stage=="field","back in the lobby panel")
	g.session.leave()
	for i in 8:await process_frame
	g.cfg.values=kept
	print("PASS  " if !bad else "FAILED  ",checks-bad," of ",checks," Maps tab checks")
	if DisplayServer.get_name()=="headless":
		g.sound.shutdown()
		OS.delay_msec(200)
		for i in 3:await process_frame
	g.quit_game()
