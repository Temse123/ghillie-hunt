class_name HuntPrefs
extends RefCounted
const FILE="user://field.cfg"
# The start-up screen has already put the window in its place.
static var placed:=false
const BINDINGS={
"forward":KEY_W,"back":KEY_S,"left":KEY_A,"right":KEY_D,"jump":KEY_SPACE,"sprint":KEY_SHIFT,
"crouch":KEY_C,"prone":KEY_Z,"slide":KEY_CTRL,"fire":-1,"aim":-2,"reload":KEY_R,"zoom_in":-4,"zoom_out":-5,
"breath":KEY_ALT,"ghillie":KEY_G,"map":KEY_M,"interact":KEY_F,"ready":KEY_Y,"lobby":KEY_L,"scores":KEY_TAB,"pause":KEY_ESCAPE,
"camera":KEY_V,"rifle_1":KEY_1,"rifle_2":KEY_2,"rifle_3":KEY_3,"stats":KEY_F3,"fullscreen":KEY_F11,
"glass":KEY_B,"mark":KEY_X,"throw":KEY_T,"zero_up":KEY_E,"zero_down":KEY_Q}
const DEFAULT={
"name":"Scout","suit":0,"gun":0,"wrap":-1,"build0":0,"build1":0,"build2":0,"view":0,"ip":"127.0.0.1","room":"","port":29836,"online":true,
"monitor":0,"resolution":0,"display":0,"vsync":false,"cap":144,"menu_cap":60,"brightness":1.0,
"preset":2,"scale":100,"aa":1,"anis":3,"fsr":0,"sharp":.45,"ao":true,"ao_quality":1,"ao_intensity":1.22,"ao_radius":1.3,
"indirect":0,"shadows":2,"shadow_range":98,"filter":2,"tree_shadow":true,"wind":1.0,"grass":2,"surface":2,"texture":2,"fog":true,"rain":2,"cloud":2,"ssr":0,
"soft_focus":false,"blur":0.0,"glow":false,"tonemap":2,"contrast":1.14,"saturation":1.02,"exposure":1.12,"vignette":.24,"grain":0.0,"aberration":0.0,
"fov":90,"weapon_fov":70,"sensitivity":1.0,"ads_sens":.85,"invert":false,"bob":.42,"shake":.45,"camera_motion":100,"hold_aim":true,"toggle_run":false,"scope_aa":1,
"cross":0,"cross_alpha":1.0,"hud":1.0,"map_size":172,"opacity":.9,"rotate":false,"zoom":1.0,"palette":false,
"bullet_cam":true,"meter":false,"rifle_set":0,"master":.74,"weapons":.72,"movement":.8,"ambience":.56,"ui":.55}
# Raise LOOK when the art direction changes. Saved values that still match an
# earlier default follow the new one; anything the player tuned is kept.
const LOOK=6
# From 1 on, a rifle wrap lasts until the next suit change. Older choices reset once.
const KIT=1
const FORMER={"tonemap":2,"contrast":1.04,"saturation":.98,"exposure":1.0,"vignette":.18}
const RES=["1360 × 816","1280 × 720","1600 × 900","1920 × 1080","2560 × 1440","3440 × 1440","3840 × 2160"]
const PIXELS=[Vector2i(1360,816),Vector2i(1280,720),Vector2i(1600,900),Vector2i(1920,1080),Vector2i(2560,1440),Vector2i(3440,1440),Vector2i(3840,2160)]
const QUALITY=["Low","Medium","High","Ultra"]
const AA=["Off","FXAA","MSAA 2×","MSAA 4×","MSAA 8×","TAA"]
const PRESETS=["Very Low","Low","Medium","High","Ultra","Custom"]
const PANELS=["Display","Quality","Lighting","World","Effects","Camera & HUD","Performance","Audio","Bindings"]
var values:=DEFAULT.duplicate()
var keys:=BINDINGS.duplicate()
var draft:Dictionary
# The match rules the player changed, kept for the next time they host.
var house:Dictionary={}
# Tests and probes never touch the saved file.
var locked:bool=false
var old_keys:Dictionary

func read(path:String=FILE)->void:
	var cfg:=ConfigFile.new()
	if cfg.load(path)==OK:
		for id in DEFAULT:values[id]=cfg.get_value("options",id,DEFAULT[id])
		if int(cfg.get_value("options","kit",0))<KIT:values.wrap=-1
		for id in BINDINGS:keys[id]=cfg.get_value("bindings",id,BINDINGS[id])
		# A key added by an update gives way to one the player already uses.
		for id in BINDINGS:
			if cfg.has_section_key("bindings",id) or keys[id]==0:continue
			for other in keys:
				if other!=id and keys[other]==keys[id]:keys[id]=0;break
		if int(cfg.get_value("options","look",0))<LOOK:
			for id in FORMER:
				if is_equal_approx(float(values[id]),float(FORMER[id])):values[id]=DEFAULT[id]
		house=cfg.get_value("host","rules",{})
	keys_apply()
func save(path:String=FILE)->void:
	if locked and path==FILE:return
	var cfg:=ConfigFile.new()
	for id in values:cfg.set_value("options",id,values[id])
	cfg.set_value("options","look",LOOK)
	cfg.set_value("options","kit",KIT)
	for id in keys:cfg.set_value("bindings",id,keys[id])
	cfg.set_value("host","rules",house)
	cfg.save(path)
func keys_apply()->void:
	for id in keys:
		if !InputMap.has_action(id):InputMap.add_action(id)
		InputMap.action_erase_events(id)
		var key:int=keys[id]
		if key==0:continue
		if key<0:
			var e:=InputEventMouseButton.new()
			e.button_index=-key
			InputMap.action_add_event(id,e)
		else:
			var e:=InputEventKey.new()
			e.physical_keycode=key
			InputMap.action_add_event(id,e)
func key_title(id:String)->String:
	var key:int=keys[id]
	if key==0:return "Unbound"
	if key<0:return ["","LMB","RMB","MMB","Wheel up","Wheel down","Wheel left","Wheel right","Mouse 4","Mouse 5"][mini(9,-key)]
	return OS.get_keycode_string(key)
func rebind(id:String,key:int)->bool:
	if key!=0 and keys.values().has(key) and keys[id]!=key:return false
	keys[id]=key;keys_apply()
	return true
# Every rifle remembers what was fitted to it.
func kit(gun:int=-1)->Array:
	if gun<0:gun=values.gun
	return [values.suit,gun,values.wrap,int(values["build%d"%gun])]
func preset(i:int)->void:
	values.preset=i
	if i==5:return
	var presets:Dictionary={"scale":[65,78,100,100,100],"aa":[0,1,1,2,3],"anis":[1,2,3,4,4],"fsr":[1,1,0,0,0],"ao":[false,false,true,true,true],"ao_quality":[0,0,1,2,3],"indirect":[0,0,0,1,3],"shadows":[0,1,2,3,4],"shadow_range":[40,68,98,130,175],"filter":[0,1,2,3,4],"tree_shadow":[false,true,true,true,true],"grass":[0,1,2,3,3],"surface":[0,1,2,3,3],"texture":[0,1,2,3,3],"fog":[false,false,true,true,true],"rain":[0,1,2,3,3],"cloud":[0,1,2,3,3],"ssr":[0,0,0,1,2],"glow":[false,false,false,true,true]}
	for k in presets:values[k]=presets[k][i]

func apply_display()->void:
	if DisplayServer.get_name()=="headless":return
	var v=values
	var screen:=clampi(v.monitor,0,DisplayServer.get_screen_count()-1)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_current_screen(screen)
	if v.display==0:
		var size:Vector2i=PIXELS[v.resolution]
		var work:=DisplayServer.screen_get_usable_rect(screen)
		DisplayServer.window_set_size(size.min(work.size))
		DisplayServer.window_set_position(work.position+(work.size-DisplayServer.window_get_size())/2)
	else:DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if v.display==1 else DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if v.vsync else DisplayServer.VSYNC_DISABLED)
func aa(view:Viewport,mode:int)->void:
	view.msaa_3d=clampi(mode-1,0,3) if mode in [2,3,4] else 0
	view.screen_space_aa=1 if mode==1 else 0
	view.use_taa=mode==5
func apply_render(view:Viewport,env:Environment,sun:DirectionalLight3D,field)->void:
	var v=values
	aa(view,v.aa)
	view.scaling_3d_mode=Viewport.SCALING_3D_MODE_FSR if v.fsr else Viewport.SCALING_3D_MODE_BILINEAR
	view.scaling_3d_scale=(float(v.scale)/100 if v.fsr<2 else [1.0,1.0,.77,.67,.59,.5][v.fsr])
	view.fsr_sharpness=v.sharp
	view.anisotropic_filtering_level=v.anis
	env.adjustment_enabled=true
	env.adjustment_contrast=v.contrast
	env.adjustment_brightness=v.brightness
	env.adjustment_saturation=v.saturation
	env.tonemap_mode=v.tonemap
	env.tonemap_exposure=v.exposure
	env.glow_enabled=v.glow
	env.ssao_enabled=v.ao
	env.ssao_radius=v.ao_radius;env.ssao_intensity=v.ao_intensity
	RenderingServer.environment_set_ssao_quality(v.ao_quality,v.ao_quality<2,.5,2,45,120)
	env.ssil_enabled=v.indirect>0
	env.sdfgi_enabled=v.indirect>=3 and RenderingServer.get_current_rendering_method()=="forward_plus" and DisplayServer.get_name()!="headless"
	env.sdfgi_cascades=3 if v.indirect==3 else 4
	env.sdfgi_min_cell_size=.42 if v.indirect==3 else .30
	env.sdfgi_use_occlusion=true
	env.sdfgi_energy=.64
	env.sdfgi_bounce_feedback=.41
	RenderingServer.environment_set_ssil_quality(maxi(0,v.indirect-1),v.indirect<3,.5,2,34,92)
	env.ssr_enabled=v.ssr>0
	env.ssr_max_steps=[8,16,32,48,72][v.ssr]
	sun.shadow_enabled=v.shadows>0
	sun.light_angular_distance=.48 if v.shadows>=3 else 0.
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if v.shadows>=3 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance=v.shadow_range
	RenderingServer.directional_shadow_atlas_set_size([512,1024,2048,4096,8192][v.shadows],true)
	RenderingServer.directional_soft_shadow_filter_set_quality(v.filter)
	if field and field.plants:
		field.plants.wind=v.wind
		field.rain_state=-1
		field.plants.leaf.set_shader_parameter("quality",[.55,.72,1.0,1.2][v.surface])
		field.land.set_shader_parameter("detail",[.35,.7,1.0,1.45][v.texture])
		field.set_shadows(v.tree_shadow)
		field.refresh_detail([.5,.72,1.0,1.25][v.grass])
		field.water.set_shader_parameter("steps",[14,20,28,40,56][v.ssr])
func options(page:int)->Array:
	var screens:=[]
	for i in DisplayServer.get_screen_count():
		screens.append("Monitor %d    %d Hz" % [i+1,DisplayServer.screen_get_refresh_rate(i)])
	match page:
		0:return [["monitor",screens],["display",["Windowed","Borderless","Exclusive"]],["resolution",RES],["vsync",null],["cap",0,300,5],["menu_cap",30,144,1],["brightness",.84,1.14,.01]]
		1:return [["preset",PRESETS],["scale",50,125,1],["aa",AA],["scope_aa",AA],["anis",["Off","2×","4×","8×","16×"]],["fsr",["Bilinear","FSR manual","FSR quality","FSR balanced","FSR performance","FSR ultra performance"]],["sharp",0,2,.05],["texture",QUALITY],["surface",QUALITY]]
		2:return [["ao",null],["ao_quality",QUALITY],["ao_radius",.3,3,.1],["ao_intensity",.1,3,.1],["indirect",["Off","Low","Medium","High","Ultra"]],["shadows",["Off","Low","Medium","High","Ultra"]],["shadow_range",30,190,5],["filter",["Hard","Soft I","Soft II","Soft III","Soft IV"]],["tree_shadow",null]]
		3:return [["grass",QUALITY],["wind",.25,1.3,.05],["fog",null],["cloud",QUALITY],["rain",QUALITY],["ssr",["Basic","Low","Medium","High","Ultra"]]]
		4:return [["glow",null],["blur",0,1,.05],["soft_focus",null],["tonemap",["Linear","Reinhard","Filmic","ACES","AgX"]],["contrast",.85,1.3,.01],["saturation",.6,1.35,.01],["exposure",.85,1.15,.01],["grain",0,.12,.005],["aberration",0,.004,.0002],["vignette",0,.55,.01]]
		5:return [["fov",60,120,1],["weapon_fov",55,90,1],["sensitivity",.1,3,.05],["ads_sens",.15,2,.05],["invert",null],["bob",0,1,.05],["shake",0,1,.05],["camera_motion",0,100,5],["hold_aim",null],["toggle_run",null],["bullet_cam",null],["hud",.8,1.35,.05],["cross",["White","Amber","Lime","Rose"]],["cross_alpha",0,1,.05],["map_size",100,270,2],["opacity",.2,1,.05],["rotate",null],["zoom",.65,3,.05],["palette",null]]
		6:return [["meter",null]]
		7:return [["master",0,1,.01],["weapons",0,1,.01],["movement",0,1,.01],["ambience",0,1,.01],["ui",0,1,.01],["rifle_set",["Match rifle","01   Classic","02   Sharp","03   Heavy","04   Dry","05   Muted"]]]
	return []
