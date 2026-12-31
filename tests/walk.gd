extends SceneTree
# Finds plants that visibly change shape as you approach them.
# Options after --: --steps=40 --preset=2
var g
func _initialize()->void:run.call_deferred()
func arg(id:String,other:String)->String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"+id+"="):return a.get_slice("=",1)
	return other
func run()->void:
	g=load("res://scenes/range.tscn").instantiate()
	root.add_child(g)
	while !g.menu or g.menu.screen!="home":await process_frame
	await g.open_field()
	root.borderless=true;root.size=Vector2i(1920,1080)
	root.position=DisplayServer.screen_get_position(root.current_screen)
	g.cfg.preset(int(arg("preset","2")));g.cfg.values.cap=0;g.cfg.values.grain=0.;g.cfg.values.fog=false;g.apply_settings()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED);Engine.max_fps=0
	g.menu.panel("");g.menu.hide();g.hud.hide();g.set_process(false);g.studio.hide()
	g.cam.keep_aspect=Camera3D.KEEP_WIDTH;g.cam.fov=85.
	var f=g.field
	for a in f.fauna.beasts:a.view.visible=false
	var steps:=int(arg("steps","40"))
	var walks:=[["meadow",Vector2(-20.,10.),Vector2(-9.6,10.)],["woods",Vector2(28.,-44.),Vector2(38.4,-44.)],["bank",Vector2(f.stream_x(50.)+3.,50.),Vector2(f.stream_x(60.4)+3.,60.4)]]
	# Coming 1% closer to everything is the same to the detail levels as a 1%
	# lower threshold. With camera and time still, any change is a plant jumping.
	for walk in walks:
		var ahead:Vector2=(walk[2]-walk[1]).normalized()
		var eye:=Vector3(walk[1].x,f.floor_at(walk[1].x,walk[1].y)+1.55,walk[1].y)
		g.clock.update(10.,Vector3.ZERO)
		g.cam.position=eye;g.cam.look_at(eye+Vector3(ahead.x,-.06,ahead.y),Vector3.UP)
		Engine.time_scale=1.
		f.atmosphere(Vector3(0,-90,0),0,.016)
		for k in 20:await process_frame
		Engine.time_scale=0.
		# Wind alone, one 60th of a second, for scale.
		var calm:=[]
		for i in 2:
			if i==1:
				Engine.time_scale=1.
				await process_frame
				Engine.time_scale=0.
			for k in 3:await process_frame
			await RenderingServer.frame_post_draw
			var img:=root.get_texture().get_image()
			img.convert(Image.FORMAT_L8);img.resize(960,540,Image.INTERPOLATE_TRILINEAR);calm.append(img.get_data())
		var gusts:=PackedInt32Array();gusts.resize(80*45);var breeze:=0
		for y in 540:
			for x in range(y%3,960,3):
				var d:=absi(calm[0][y*960+x]-calm[1][y*960+x])
				if d>2:gusts[(y/12)*80+x/12]+=d;breeze+=d
		var windy:=0
		for q in gusts:windy+=int(q>480)
		gusts.sort()
		print("WIND %-7s mean change per frame %.3f  blocks moving clearly %d of 3600  largest %.0f"%[walk[0],breeze/172800.,windy,gusts[-1]/48.])
		var last:=PackedByteArray();var noise:=0.
		var worst:=[];var changed:=0.;var clear:=0
		for i in range(-3,steps):
			root.mesh_lod_threshold=pow(.99,maxi(i,0))
			for k in 3:await process_frame
			await RenderingServer.frame_post_draw
			var img:=root.get_texture().get_image()
			# --keep=bank:36,37 saves those steps of one view.
			var keep:=arg("keep",":").split(":")
			if keep[0]==walk[0] and str(i) in keep[1].split(","):img.save_png("%s/pop-%s-%d.png"%[arg("out",""),walk[0],i])
			img.convert(Image.FORMAT_L8)
			img.resize(960,540,Image.INTERPOLATE_TRILINEAR)
			var now:=img.get_data()
			if i>-3:
				var sum:=PackedInt32Array();sum.resize(80*45)
				var all:=0
				for y in 540:
					var row:=(y/12)*80
					for x in range(y%3,960,3):
						var d:=absi(now[y*960+x]-last[y*960+x])
						if d>2:sum[row+x/12]+=d;all+=d
				if i<1:noise=maxf(noise,all/172800.)
				else:
					changed+=all/172800.
					for q in sum.size():
						if sum[q]>48*10:clear+=1
						if sum[q]>48*6:worst.append([sum[q]/48.,i,q%80*24,q/80*24])
			last=now
		worst.sort_custom(func(p,q):return p[0]>q[0])
		print("POP %-7s still noise %.3f  mean change per 1%% closer %.3f  blocks jumping clearly %d of %d  largest %s"%[walk[0],noise,changed/(steps-1),clear,3600*(steps-1),str(worst.slice(0,5).map(func(j):return "%.0f@%d(%d,%d)"%j))])
	root.mesh_lod_threshold=1.
	Engine.time_scale=1.
	g.quit_game()
