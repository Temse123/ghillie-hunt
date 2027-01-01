extends SceneTree
# The benchmark from the settings page runs once, reports, and stays on the menu.
func _initialize()->void:run.call_deferred()
func run()->void:
	var g=load("res://scenes/range.tscn").instantiate();root.add_child(g)
	while !g.menu or g.menu.screen!="home":await process_frame
	var starts:=0;var was:=false
	var quit_seen:=false
	g.begin_benchmark()
	var until:=Time.get_ticks_msec()+60000;var ended:=0
	while Time.get_ticks_msec()<until:
		await process_frame
		if g.benchmark and !was:starts+=1;print("starts at ",Time.get_ticks_msec())
		if g.benchmark:g.bench_time+=.05
		if was and !g.benchmark:ended=Time.get_ticks_msec();print("ends, screen ",g.menu.screen)
		was=g.benchmark
		if ended and Time.get_ticks_msec()-ended>4000:break
	print("BENCHMARK starts ",starts," screen ",g.menu.screen," showing ",g.showing)
	quit(0 if starts==1 and g.menu.screen=="home" else 1)
