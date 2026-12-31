extends SceneTree
# Hunters lying and crouching in plants, dry and in rain, near and far, with time
# stopped. Prints how much each group of hunters stands out from the plants they
# cover, and how bright the whole picture is. Options after --: --out=dir
# --tag=name --hours=12.5,17.8 --presets=2 --quiet (no pictures)
var g
var eyes:Array=[]
func _initialize()->void:run.call_deferred()
func arg(id:String,other:String)->String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"+id+"="):return a.get_slice("=",1)
	return other
func picture()->Image:
	for i in 14:await process_frame
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	return img
func run()->void:
	g=load("res://scenes/range.tscn").instantiate()
	root.add_child(g)
	while !g.menu or g.menu.screen!="home":await process_frame
	await g.open_field()
	root.borderless=true;root.size=Vector2i(1920,1080)
	root.position=DisplayServer.screen_get_position(root.current_screen)
	g.menu.panel("");g.menu.hide();g.hud.hide();g.set_process(false);g.studio.hide()
	g.cam.keep_aspect=Camera3D.KEEP_WIDTH
	var f=g.field
	for a in f.fauna.beasts:a.view.visible=false
	seed(5)
	# Hunters fan out in front of each camera, near and far.
	var spots:=[Vector2(30.,24.),Vector2(-34.,8.),Vector2(8.,-40.)]
	var crowd:=[]
	for at in spots:
		var best:=0.;var clear:=-1.
		for k in 24:
			var a:=k*TAU/24.
			var room:=0.
			for d in range(3,34):
				var q:Vector2=at+Vector2(sin(a),cos(a))*d
				if f.in_stone(q) or f.water_distance(q.x,q.y)<1.:break
				var line:float=f.floor_at(q.x,q.y)-f.floor_at(at.x,at.y)
				if absf(line)>4.:break
				room+=1.
			if room>clear:clear=room;best=a
		var eye:=Vector3(at.x,f.floor_at(at.x,at.y)+1.65,at.y)
		var ahead:=Vector2(sin(best),cos(best))
		var goal:Vector2=at+ahead*16.
		eyes.append([eye,Vector3(goal.x,f.floor_at(goal.x,goal.y)+.6,goal.y)])
		for i in 12:
			var far:=i>=6
			var d:=(20.+randf()*8.) if far else (4.5+randf()*3.)
			var side:=((i%6)-2.5)*(.23 if far else .27)
			var q:Vector2=at+ahead.rotated(side)*d
			var hunter=g.Body.new()
			root.add_child(hunter)
			hunter.setup([0,1,2,5,10,12][i%6],i%3,-1)
			hunter.position=Vector3(q.x,f.floor_at(q.x,q.y),q.y)
			hunter.rotation.y=randf()*TAU
			hunter.pose(.5,2. if i%2 else 1.,0.,0.,false,false,false,0.)
			crowd.append([hunter,far])
	for i in 20:await process_frame
	for preset in arg("presets","2").split(","):
		g.cfg.preset(int(preset));g.cfg.values.cap=0;g.cfg.values.grain=0.;g.apply_settings()
		for hour in arg("hours","12.5,17.8").split(","):
			for wet in [0,2]:
				g.clock.settings(g.cfg.values,wet);g.clock.rain.hide()
				var sums:={false:[],true:[]};var light:=0.;var green:=0.
				for e in eyes.size():
					Engine.time_scale=1.
					for h in crowd:h[0].show()
					g.cam.position=eyes[e][0];g.cam.look_at(eyes[e][1],Vector3.UP);g.cam.fov=80.
					g.clock.update(float(hour),eyes[e][0])
					for i in 12:
						f.atmosphere(eyes[e][0]-Vector3.UP*1.6,wet,.016)
						await process_frame
					Engine.time_scale=0.
					for i in 4:await process_frame
					var with:Image=await picture()
					if !OS.get_cmdline_user_args().has("--quiet"):
						with.save_png("%s/%s-%d-%s-%s-p%s.png"%[arg("out","."),arg("tag","rain"),e,hour,"wet" if wet else "dry",preset])
					var both:=PackedByteArray()
					for far in [false,true]:
						for h in crowd:h[0].visible=h[1]!=far
						var gone:Image=await picture()
						var a:=with.get_data();var b:=gone.get_data()
						var n:=0;var da:=Vector3.ZERO;var db:=Vector3.ZERO;var gap:=0.
						for i in range(0,a.size(),9):
							if absi(a[i]-b[i])+absi(a[i+1]-b[i+1])+absi(a[i+2]-b[i+2])<16:continue
							n+=1;da+=Vector3(a[i],a[i+1],a[i+2]);db+=Vector3(b[i],b[i+1],b[i+2])
						if n>40:sums[far].append([da/n,db/n,n])
						both=b
					var total:=0.;var tint:=0.;var count:=0
					for i in range(0,both.size(),15):
						total+=.3*both[i]+.59*both[i+1]+.11*both[i+2]
						tint+=maxi(both[i],maxi(both[i+1],both[i+2]))-mini(both[i],mini(both[i+1],both[i+2]));count+=1
					light+=total/count;green+=tint/count
				var line:=""
				for far in [false,true]:
					var hunter:=0.;var plants:=0.;var differ:=0.;var n:=0
					for s in sums[far]:
						hunter+=s[0].dot(Vector3(.3,.59,.11))*s[2];plants+=s[1].dot(Vector3(.3,.59,.11))*s[2]
						differ+=(s[0]-s[1]).length()*s[2];n+=s[2]
					line+="  %s hunter %5.1f plants %5.1f colour gap %4.1f (%d px)"%["far " if far else "near",hunter/maxi(1,n),plants/maxi(1,n),differ/maxi(1,n),n]
				print("RAIN preset %s hour %-5s %s  picture light %5.1f colour %4.1f%s"%[preset,hour,"wet" if wet else "dry",light/eyes.size(),green/eyes.size(),line])
	Engine.time_scale=1.
	for h in crowd:h[0].queue_free()
	g.quit_game()
