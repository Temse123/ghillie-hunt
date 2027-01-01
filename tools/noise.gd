extends SceneTree
# Draws the noise pictures in assets/noise. Making them while the game runs took
# a sixth of a second each. Run with: godot --headless --path . -s tools/noise.gd
func put(id:String,noise:FastNoiseLite,side:int,mips:bool,bump:float=0.)->void:
	var t:=NoiseTexture2D.new()
	t.width=side;t.height=side;t.seamless=true;t.generate_mipmaps=mips
	if bump>0.:t.as_normal_map=true;t.bump_strength=bump
	t.noise=noise
	await t.changed
	while !t.get_image():await process_frame
	var image:=t.get_image()
	print(id," ",image.get_size()," ",image.get_format()," mips ",image.has_mipmaps()," ",ResourceSaver.save(ImageTexture.create_from_image(image),"res://assets/noise/"+id+".res",ResourceSaver.FLAG_COMPRESS))
func _initialize()->void:run.call_deferred()
func run()->void:
	var heaps:=FastNoiseLite.new()
	heaps.noise_type=FastNoiseLite.TYPE_SIMPLEX_SMOOTH;heaps.seed=41
	heaps.frequency=.0068;heaps.fractal_octaves=5;heaps.fractal_gain=.52
	heaps.domain_warp_enabled=true;heaps.domain_warp_amplitude=26.;heaps.domain_warp_frequency=.011
	await put("clouds",heaps,512,true)
	var puffs:=FastNoiseLite.new()
	puffs.seed=19;puffs.frequency=.021;puffs.fractal_octaves=4
	await put("puffs",puffs,256,true)
	var earth:=FastNoiseLite.new()
	earth.frequency=.056;earth.fractal_octaves=5
	await put("earth",earth,512,true)
	var waves:=FastNoiseLite.new()
	waves.seed=5;waves.frequency=.022;waves.fractal_octaves=3
	await put("ripple",waves,512,true,9.)
	quit()
