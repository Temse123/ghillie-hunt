extends SceneTree
# Counts the animals on every map and size, and what they cost to run and send.
# Options after --: --map=3 --size=1 --season=1 --ticks=1200 --men=16 --hour=22
const Land=preload("res://scripts/world/valley.gd")
const R=preload("res://resources/rules.gd")
class Dummy:
	var position:=Vector3.ZERO
	var velocity:=Vector3.ZERO
	var posture:=0.
	var sliding:=0.
	var life:=1
	func alive()->bool:return true
func opt(id:String,other:int)->int:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"+id+"="):return int(a.get_slice("=",1))
	return other
func _initialize()->void:run.call_deferred()
func run()->void:
	for map in [3]:
		if opt("map",map)!=map:continue
		for size in 3:
			if opt("size",size)!=size:continue
			var rules:=R.DEFAULT.duplicate()
			rules.map=map;rules.size=size;rules.season=opt("season",0)
			var began:=Time.get_ticks_msec()
			var land=Land.new();root.add_child(land)
			await land.build(rules,false)
			var f=land.fauna
			f.set_physics_process(false)
			var kinds:={}
			for b in f.beasts:kinds[b.kind]=kinds.get(b.kind,0)+1
			var birds:=0
			for flock in f.flocks:birds+=3+flock.id%3
			# Hunters who keep running through, which stirs up as much as can be.
			var men:={}
			for i in opt("men",0):
				var p:=Dummy.new()
				p.position=f.ground(cos(i*2.4)*land.radius*.6,sin(i*2.4)*land.radius*.6)
				p.velocity=Vector3.RIGHT.rotated(Vector3.UP,i*1.7)*[1.1,2.3,4.7,7.][i%4];p.posture=[2.,1.,0.,0.][i%4]
				men[i+1]=p
			f.people=men;f.hour=opt("hour",9)
			f.parcels(9);f.parcels(9);f.parcels(9)
			var worst:=0
			var sent:=0
			var largest:=0
			var parts:=0
			var t0:=Time.get_ticks_usec()
			for i in opt("ticks",1200):
				var t:=Time.get_ticks_usec()
				f._physics_process(1/60.)
				if i%9==0:
					f.share()
					for part in f.parcels(9):sent+=part.size();parts+=1;largest=maxi(largest,part.size())
				worst=maxi(worst,Time.get_ticks_usec()-t)
				for p in men.values():
					p.position+=p.velocity/60.
					if land.beyond(p.position.x,p.position.z)>-5.:p.velocity=-p.velocity
			var span:float=opt("ticks",1200)/60.
			print("map %d size %d: %s = %d animals, %d flocks, %d songbirds. %.3f ms a tick, worst %.2f. Each guest gets %.0f bytes/s in %.1f packets/s, largest %d, all at once %s. perches %d. built in %d ms"%[map+1,R.SIZES[size]*2,kinds,f.beasts.size(),f.flocks.size(),birds,(Time.get_ticks_usec()-t0)*.001/opt("ticks",1200),worst*.001,sent/span,parts/span,largest,f.snapshot().map(func(p):return p.size()),f.perches.size(),Time.get_ticks_msec()-began])
			land.queue_free()
			await process_frame
	quit()
