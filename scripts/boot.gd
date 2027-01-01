extends Control
# The first thing on the screen. The title picture stands still while the game
# itself is read on another thread, so the window answers from the start.
const TITLE=preload("res://resources/menu/title.webp")
const GAME="res://scenes/range.tscn"
var meter:=ColorRect.new()
var queue:Array=[]
# Sounds stay in memory from here until the game holds them itself.
var read:Array=[]
var total:=1
var shown:=0.
var asked:=false

func _ready()->void:
	if OS.get_cmdline_user_args().has("--server"):
		enter.call_deferred(load(GAME));return
	# The window takes its place once, before there is anything to see.
	var prefs:=HuntPrefs.new();prefs.read()
	if !OS.get_cmdline_user_args().has("--probe"):prefs.apply_display();HuntPrefs.placed=true
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var shot:=TextureRect.new()
	shot.texture=TITLE
	shot.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;shot.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	shot.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(shot);shot.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var track:=ColorRect.new();track.color=Color(1,1,1,.14)
	meter.color=Color("cbe36b")
	for bar in [track,meter]:
		add_child(bar);bar.set_anchors_preset(PRESET_BOTTOM_WIDE)
		bar.offset_top=-4;bar.offset_bottom=0
	meter.anchor_right=0.
	gather("res://assets/audio")
	queue.append(GAME)
	total=queue.size()
	# The picture comes first.
	await get_tree().process_frame
	for path in queue:ResourceLoader.load_threaded_request(path)
	asked=true

func gather(folder:String)->void:
	for item in ResourceLoader.list_directory(folder):
		if item.ends_with("/"):gather(folder+"/"+item.trim_suffix("/"))
		elif item.get_extension()=="wav":queue.append(folder+"/"+item)

func _process(_dt:float)->void:
	if !asked:return
	var part:=[0.]
	var state:=ResourceLoader.load_threaded_get_status(GAME,part)
	while !queue.is_empty() and queue[0]!=GAME and ResourceLoader.load_threaded_get_status(queue[0])!=ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		read.append(ResourceLoader.load_threaded_get(queue.pop_front()))
	shown=maxf(shown,.85*part[0]+.15*(1.-float(queue.size()-1)/total))
	meter.anchor_right=shown
	if state==ResourceLoader.THREAD_LOAD_IN_PROGRESS or queue.size()>1:return
	asked=false
	# Draw the full bar before the game takes over.
	await get_tree().process_frame
	enter(ResourceLoader.load_threaded_get(GAME))

func enter(scene:PackedScene)->void:
	var game:=scene.instantiate()
	get_tree().root.add_child(game)
	get_tree().current_scene=game
	# One frame longer, so that no empty frame shows in between.
	await get_tree().process_frame
	queue_free()
