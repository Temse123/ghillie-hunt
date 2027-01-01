extends SceneTree
# Attachments, builds on the wire, the full wrap and the loadout page. Headless.
const K=preload("res://resources/kit.gd")
const R=preload("res://resources/rules.gd")
const Gun=preload("res://scripts/combat/rifle.gd")
const Wire=preload("res://scripts/networking/wire.gd")
const Pawn=preload("res://scenes/hunter.tscn")
const P=preload("res://scripts/settings/preferences.gd")
const V=preload("res://scripts/movement/view.gd")
var fails:=0
func check(ok:bool,what:String)->void:
	if !ok:fails+=1
	print("  ok   " if ok else "  FAIL ",what)
func _initialize()->void:run.call_deferred()
func run()->void:
	for gun in 3:
		var bare:=K.rifle(gun)
		check(bare==K.rifles[gun] and bare.kick==[.052,.035,.075][gun],"rifle %d is unchanged with nothing fitted"%gun)
		var hush:=K.rifle(gun,Parts.with(0,Parts.MUZZLE,1))
		check(hush.noise<35. and hush.flash==0. and hush.muzzle==1 and hush.kick<bare.kick,"suppressor: quieter, no flash")
		check(K.rifle(gun,Parts.with(0,Parts.BARREL,2)).speed>bare.speed and K.rifle(gun,Parts.with(0,Parts.BARREL,1)).aim_time<bare.aim_time,"barrels change speed and handling")
		check(K.rifle(gun,Parts.with(0,Parts.MAGAZINE,1)).capacity>bare.capacity and K.rifle(gun,Parts.with(0,Parts.MAGAZINE,2)).reload_time<bare.reload_time,"magazines change rounds and reload")
	check(!Parts.valid(-1) and !Parts.valid(3) and !Parts.valid(1<<10) and Parts.valid(Parts.with(Parts.with(0,0,2),4,2)),"broken builds are refused")
	# A hunter with a full build survives the trip to other machines.
	var build:=0
	for j in Parts.SLOTS.size():build=Parts.with(build,j,1+j%2)
	var p=Pawn.instantiate();root.add_child(p)
	var q=Pawn.instantiate();root.add_child(q)
	p.pid=7;p.gun=2;p.build=build;p.wrap=K.BARE;p.deploy(Vector3(1,2,3),R.DEFAULT);p.lag=40
	var bytes:=PackedByteArray();Wire.pack(bytes,p)
	var back:=Wire.unpack(bytes)
	q.reconcile(back[7],false,R.DEFAULT)
	check(bytes.size()==Wire.SIZE and q.build==build and q.gun==2 and q.wrap==K.BARE and int(back[7][39])==40,"build and delay arrive")
	q.build=0;q.reconcile(p.packet(),true,R.DEFAULT)
	check(q.build==build,"own packet carries the build")
	# Zeroing holds for every barrel.
	var worst:=0.
	for gun in 3:
		for barrel in 3:
			var b:=Parts.with(0,Parts.BARREL,barrel)
			var v:Vector3=Ballistics.lift(Vector3.FORWARD,Ballistics.rise(gun,R.DEFAULT,200.,b))*K.rifle(gun,b).speed
			worst=maxf(worst,absf(Ballistics.at(Vector3.ZERO,v,Ballistics.pull(gun,R.DEFAULT,Vector3.ZERO,b),200./-v.z).y))
	check(worst<.01,"every barrel meets its zero at 200 m, off by %.4f m"%worst)
	# Steadier on a bipod, and only when rested. Recoil follows the brace.
	var c:=V.new();c.cfg=P.new();root.add_child(c)
	var spread:=func(b:int,brace:float)->float:
		p.build=b;p.brace=brace;p.aiming=true;c.time=0.;c.lungs=0.;c.pulse=0.;c.unrest=.002
		var sum:=0.
		for i in 900:
			c.time+=1./60.
			sum+=c.tremor(1./60.,p,1.).length()
		return sum
	var pod:=Parts.with(0,Parts.SUPPORT,1)
	check(spread.call(pod,1.)<spread.call(0,1.)*.7 and is_equal_approx(spread.call(pod,0.),spread.call(0,0.)),"a bipod only helps a rested rifle")
	# The wrap leaves no gap along the rifle, whatever is fitted.
	for gun in 3:
		for b in [0,1,2,Parts.with(1,Parts.BARREL,2),Parts.with(0,Parts.BARREL,1),build]:
			var mesh:Mesh=Gun.make_model(gun,0,b)
			check(mesh.get_surface_count()==2,"rifle %d build %d is wrapped"%[gun,b])
			var tip:float=-Gun.Smith.length(gun,b) if Parts.at(b,Parts.MUZZLE)==1 else Gun.Smith.tip(gun,b)
			var seen:={}
			var high:=-1.
			for point in mesh.surface_get_arrays(1)[Mesh.ARRAY_VERTEX]:
				if point.y<-.05:seen[floori(point.z*20.)]=true
				if point.z>.06 or point.z<Gun.Smith.glass(gun,b).z-.02:high=maxf(high,point.y)
			var gaps:=0
			for section in range(ceili((tip+.06)*20.),7):
				if !seen.has(section):gaps+=1
			check(gaps==0 and high<-.03,"no bare stretch and a clear view, %d gaps, top %.3f"%[gaps,high])
	check(Gun.make_model(1,K.BARE,build).get_surface_count()==1,"no wrap shows the bare rifle")
	# The page keeps what is picked at once, for every rifle on its own.
	var g=load("res://scenes/range.tscn").instantiate();root.add_child(g)
	while !g.menu or g.menu.screen!="home":await process_frame
	g.probing=true;g.cfg.locked=true
	g.cfg.values=P.DEFAULT.duplicate()
	g.menu.open_loadout();g.menu.preview_suit(5);g.menu.rotary=true;g.menu.preview_rifle(1);g.menu.fit_part(Parts.MUZZLE,1)
	g.menu.preview_rifle(2);g.menu.fit_part(Parts.SUPPORT,1);g.menu.return_page()
	check(g.cfg.kit()==[5,2,-1,pod] and g.cfg.kit(1)==[5,1,-1,1],"picks are kept without a button")
	g.session.port=31977
	assert(g.session.host("Scout","",R.DEFAULT.merged({"warmup":false},true),g.cfg.kit(),false,true)==OK)
	g.session.start()
	while g.session.stage!="field":await process_frame
	var me=g.session.me()
	check(me.suit==5 and me.gun==2 and me.build==pod and me.wrap==5,"the match starts with them")
	check(!g.session.gear_ok([0,0,-1,3]) and !g.session.gear_ok([0,0,-3,0]) and g.session.gear_ok([0,0,-1]),"the host checks a kit")
	g.choose(g.cfg.kit(1))
	check(me.gun==1 and me.build==1,"rifle keys bring that rifle's own parts")
	var heard:=[]
	g.session.effect.connect(func(kind,args):if kind=="shot":heard.append(args))
	for i in 20:await physics_frame
	me.bolt=0.;me.reload=0.
	g.session.action(PackedFloat32Array([0,0,0,0,0,.2,0,16]))
	check(heard.size()==1 and heard[0][6]==1,"a shot tells what is fitted")
	for i in 20:await process_frame
	g.session.leave()
	for i in 20:await process_frame
	print("LOADOUT ","PASS" if fails==0 else "%d FAILED"%fails)
	g.quit_game()
