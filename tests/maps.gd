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
	root.get_texture().get_image().save_png("%s/%d-maps%d-%s.png"%[arg("out",""),root.size.y,g.R.MAPS.size(),id])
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
	var n:int=R.MAPS.size()
	if arg("size",""):
		var s:PackedStringArray=arg("size","").split("x")
		root.borderless=true;root.size=Vector2i(int(s[0]),int(s[1]))
		root.position=DisplayServer.screen_get_position(root.current_screen)
	for i in n:check(R.MAPS[i]=="Map#%d"%(i+1),"name "+str(i))
	check(["PLAY","LOADOUT","MAPS","SETTINGS"].all(func(t):return words().has(t)),"tabs")
	var began:=Time.get_ticks_usec()
	press("MAPS")
	print("Maps opened in ",(Time.get_ticks_usec()-began)/1000," ms")
	check(m.screen=="maps" and cards().size()==n,"one card for each map")
	for i in n:
		cards()[i].pressed.emit()
		check(m.viewed==i and words().has(R.MAPS[i]),"shows "+R.MAPS[i])
		check(!Atlas.about(i).is_empty() and words().has(Atlas.about(i)),"text for "+R.MAPS[i])
		check(Atlas.photo(i)!=null and Atlas.layout(i)!=null,"pictures for "+R.MAPS[i])
		if Atlas.photo(i):check(Atlas.photo(i).get_image().has_mipmaps(),"mipmaps for "+R.MAPS[i])
		await snap("map%d"%(i+1))
		check(fits(),"fits the screen "+R.MAPS[i])
	# The same maps in snow.
	m.viewed_season=1
	for i in n:
		m.viewed=i;m.maps();await process_frame
		check(words().has(R.MAPS[i]+" Snow") and words().has(Atlas.about(i,1)) and Atlas.about(i,1)!=Atlas.about(i),"snow text for "+R.MAPS[i])
		check(Atlas.photo(i,1)!=null and Atlas.layout(i,1)!=null and Atlas.photo(i,1)!=Atlas.photo(i) and fits(),"snow pictures for "+R.MAPS[i])
	m.viewed_season=0
	check(Atlas.photo(99)==null and Atlas.about(99)=="" and Atlas.about(-1)=="","missing entries are empty")
	m.escape()
	check(m.screen=="home","Escape goes home")
	for i in n:
		m.open_maps()
		cards()[i].pressed.emit()
		press("HOST ON THIS MAP")
		check(m.screen=="host" and m.rules.map==i,"host page has "+R.MAPS[i])
	await snap("host")
	check(fits(),"host page fits")
	# From the host page the rules survive both ways back.
	m.rules.minutes=23;m.code="pass"
	press("VIEW MAPS")
	await snap("fromhost")
	cards()[0].pressed.emit()
	press("BACK")
	check(m.screen=="host" and m.rules.map==n-1 and m.rules.minutes==23 and m.code=="pass","Back keeps the rules")
	press("VIEW MAPS");cards()[0].pressed.emit();press("USE THIS MAP")
	check(m.screen=="host" and m.rules.map==0 and m.rules.minutes==23,"Use this map keeps the other rules")
	# The other tabs still show the bar after the Maps tab.
	m.home();press("MAPS");press("LOADOUT")
	check(m.screen=="loadout" and words().has("MAPS"),"Loadout after Maps")
	press("MAPS");press("SETTINGS")
	check(m.screen=="settings" and words().has("MAPS"),"Settings after Maps")
	press("MAPS");m.escape()
	check(m.screen=="home","home again")
	# An open room stays as it is until Apply.
	m.code=""
	g.session.port=int(arg("port","31985"))
	check(g.session.host("Scout","",R.DEFAULT.merged({"warmup":false},true),g.cfg.kit(),false,true)==OK,"room opens")
	await process_frame
	var before:int=g.session.rules.hash()
	m.edit_rules();m.rules.minutes=31
	press("VIEW MAPS")
	check(!words().has("PLAY"),"no tabs inside a room")
	cards()[n-1].pressed.emit();press("USE THIS MAP")
	check(m.screen=="host" and m.editing and m.rules.map==n-1 and m.rules.minutes==31,"rules page is back")
	check(g.session.active and g.session.stage=="lobby" and g.session.rules.hash()==before,"room untouched")
	press("APPLY")
	check(g.session.rules.map==n-1 and g.session.rules.minutes==31 and m.screen=="lobby","Apply changes the map")
	check(words().has(R.MAPS[n-1]),"lobby shows the name")
	await snap("lobby")
	m.edit_rules();press("VIEW MAPS");m.escape();m.escape()
	check(m.screen=="lobby" and g.session.active,"Escape twice returns to the lobby")
	# Names on the loading screen, tactical map, scoreboard and pause page.
	if arg("out","") and n==3:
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
	m.edit_rules();press("VIEW MAPS");cards()[1].pressed.emit()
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
