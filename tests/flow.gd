extends SceneTree
# Films the river from above and a fall from the front, then measures which way
# and how fast the pattern moves and how much it flickers. Run with --fixed-fps 60.
# Options after --: --out=dir --tag=name --preset=2
var g
func _initialize()->void:run.call_deferred()
func arg(id:String,other:String)->String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"+id+"="):return a.get_slice("=",1)
	return other
# Vertical shift of b against a, in pixels of the small picture, positive is down.
func shift(a:PackedByteArray,b:PackedByteArray,w:int,h:int,reach:int)->Array:
	var best:=1e9;var at:=0;var still:=0.
	for d in range(-reach,reach+1):
		var sum:=0.;var n:=0
		for y in range(reach,h-reach,2):
			for x in range(0,w,2):
				var e:=float(a[y*w+x]-b[(y+d)*w+x]);sum+=e*e;n+=1
		sum/=n
		if d==0:still=sum
		if sum<best:best=sum;at=d
	return [at,best,still]
func run()->void:
	g=load("res://scenes/range.tscn").instantiate()
	root.add_child(g)
	while !g.menu or g.menu.screen!="home":await process_frame
	await g.open_field()
	root.borderless=true;root.size=Vector2i(1920,1080)
	root.position=DisplayServer.screen_get_position(root.current_screen)
	g.cfg.preset(int(arg("preset","2")));g.cfg.values.cap=0;g.cfg.values.grain=0.;g.apply_settings()
	g.menu.panel("");g.menu.hide();g.hud.hide();g.set_process(false);g.studio.hide()
	g.cam.keep_aspect=Camera3D.KEEP_WIDTH
	var f=g.field
	for a in f.fauna.beasts:a.view.visible=false
	var fall:Vector4=f.falls[1]
	var out:=-Vector2(fall.x,fall.y).normalized()
	var x:float=f.stream_x(70.)
	# Name, eye, target, screen up, field of view, crop (0-1), expected direction
	var films:=[
		["river",Vector3(x,f.pond_y+3.4,70.),Vector3(x,f.pond_y,70.),Vector3(0,0,1),50.,Rect2(.40,.05,.2,.9),1],
		["mouth",Vector3(f.stream_x(108.),f.pond_y+3.4,108.),Vector3(f.stream_x(108.),f.pond_y,108.),Vector3(0,0,1),50.,Rect2(.40,.05,.2,.9),1],
		["fall",Vector3(fall.x+out.x*7.,fall.w+3.,fall.y+out.y*7.),Vector3(fall.x,fall.w+4.,fall.y),Vector3.UP,60.,Rect2(.46,.15,.08,.7),1],
		["foot",Vector3(fall.x+out.x*4.2,fall.w+1.6,fall.y+out.y*4.2),Vector3(fall.x+out.x*1.4,fall.w,fall.y+out.y*1.4),Vector3.UP,75.,Rect2(.3,.4,.4,.5),0]]
	for film in films:
		g.cam.position=film[1];g.cam.look_at(film[2],film[3]);g.cam.fov=film[4]
		g.clock.update(12.5,film[1])
		for i in 90:
			f.atmosphere(film[1]-Vector3.UP*1.6,0,.016)
			await process_frame
		var c:Rect2=film[5]
		var box:=Rect2i(int(c.position.x*1920),int(c.position.y*1080),int(c.size.x*1920),int(c.size.y*1080))
		var w:=box.size.x/4;var h:=box.size.y/4
		var clips:=[]
		for i in 48:
			await process_frame
			await RenderingServer.frame_post_draw
			var img:=root.get_texture().get_image()
			if i%8==0 and i<32 and arg("out","")!="":img.save_png("%s/%s-%s-%02d.png"%[arg("out",""),arg("tag","flow"),film[0],i])
			img=img.get_region(box);img.convert(Image.FORMAT_L8);img.resize(w,h,Image.INTERPOLATE_BILINEAR)
			clips.append(img.get_data())
		# The bed never moves, so take the average picture away before matching.
		var mean:=PackedFloat32Array();mean.resize(w*h)
		for c2 in clips:
			for k in w*h:mean[k]+=c2[k]/48.
		var moving:=[]
		for c2 in clips:
			var m:=PackedByteArray();m.resize(w*h)
			for k in w*h:m[k]=clampi(roundi(128.+(c2[k]-mean[k])*2.),0,255)
			moving.append(m)
		var moves:=[];var gap:=2 if film[0]=="fall" else 3
		for i in range(0,48-gap,5):moves.append(shift(moving[i],moving[i+gap],w,h,24))
		# Flicker: brightness that flips back within two frames instead of travelling.
		var flip:=0.;var step:=0.;var blink:=0;var n:=0
		for i in range(1,47):
			for k in range(i%7,w*h,7):
				var p:int=clips[i-1][k];var q:int=clips[i][k];var r:int=clips[i+1][k]
				step+=absi(q-p)
				if (q-p)*(r-q)<0:
					flip+=mini(absi(q-p),absi(r-q))
					if mini(absi(q-p),absi(r-q))>24:blink+=1
				n+=1
		var down:=moves.filter(func(m):return m[0]>0).size();var up:=moves.filter(func(m):return m[0]<0).size()
		print("FLOW %-6s preset %s  shifts over %d frames %s  downstream %d upstream %d of %d  step %.2f flip-back %.2f  hard blinks %.3f%%"%[film[0],arg("preset","2"),gap,str(moves.map(func(m):return m[0])),down,up,moves.size(),step/n,flip/n,100.*blink/n])
	g.quit_game()
