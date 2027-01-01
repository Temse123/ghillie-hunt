extends RefCounted
const F=preload("res://scripts/world/forge.gd")
const G=preload("res://scripts/world/ghillie.gd")
const K=preload("res://resources/kit.gd")
# Sections run upwards, proximal end at +Y. The same cutting pattern
# positions the underlying garment and its rows of attachment points.
const JACKET=[
	Vector4(-.363,.046,.042,.016),Vector4(-.34,.181,.136,.022),
	Vector4(-.291,.204,.148,.016),Vector4(-.243,.201,.143,.011),
	Vector4(-.205,.175,.124,.012),Vector4(-.154,.168,.127,.01),
	Vector4(-.125,.182,.142,.014),Vector4(-.108,.174,.131,.017),
	Vector4(-.065,.185,.143,.017),Vector4(.025,.202,.145,.008),
	Vector4(.125,.225,.152,0),Vector4(.195,.232,.148,.003),
	Vector4(.246,.247,.137,.007),Vector4(.277,.235,.118,.008),
	Vector4(.303,.201,.105,.008),Vector4(.325,.127,.099,0),
	Vector4(.345,.106,.091,-.006),Vector4(.358,.069,.064,-.01)]
const COWL=[
	Vector4(-.222,.209,.197,.016),Vector4(-.195,.184,.186,.009),
	Vector4(-.139,.154,.18,.001),Vector4(-.076,.14,.171,-.004),
	Vector4(-.021,.134,.168,-.007),Vector4(.049,.132,.166,-.009),
	Vector4(.078,.126,.161,-.004),Vector4(.118,.11,.139,-.002),
	Vector4(.149,.075,.096,.006),Vector4(.166,.04,.052,.008),
	Vector4(.17,0.,0.,.009)]
const SLEEVE=[
	Vector4(-.21,.025,.026,.013),Vector4(-.182,.068,.068,.012),
	Vector4(-.148,.074,.077,.01),Vector4(-.125,.069,.069,.004),
	Vector4(-.098,.081,.077,.002),Vector4(-.058,.078,.078,0),
	Vector4(.046,.085,.088,-.003),Vector4(.118,.091,.091,0),
	Vector4(.161,.085,.086,.004),Vector4(.205,.063,.062,.003),
	Vector4(.221,.019,.018,0)]
const LOWER=[
	Vector4(-.181,.038,.037,0),Vector4(-.165,.052,.052,0),
	Vector4(-.115,.055,.054,0),Vector4(-.099,.063,.065,0),
	Vector4(-.071,.057,.059,0),Vector4(-.032,.067,.064,.003),
	Vector4(.045,.075,.073,.004),Vector4(.097,.074,.074,.002),
	Vector4(.124,.064,.063,0),Vector4(.143,.073,.072,.004),
	Vector4(.174,.066,.064,0),Vector4(.201,.026,.024,0)]
const TROUSERS=[
	Vector4(-.258,.034,.033,-.004),Vector4(-.217,.081,.084,-.004),
	Vector4(-.172,.087,.09,0),Vector4(-.142,.082,.08,0),
	Vector4(-.118,.093,.099,.01),Vector4(-.09,.09,.086,.006),
	Vector4(-.029,.097,.102,.007),Vector4(.102,.111,.122,.01),
	Vector4(.181,.12,.131,.008),Vector4(.232,.108,.121,.01),
	Vector4(.267,.067,.073,.01)]
const GAITER=[
	Vector4(-.212,.047,.048,0),Vector4(-.181,.067,.072,0),
	Vector4(-.128,.066,.068,0),Vector4(-.1,.081,.086,.006),
	Vector4(-.069,.073,.072,.006),Vector4(-.034,.075,.085,.01),
	Vector4(.075,.09,.099,.015),Vector4(.134,.087,.092,.006),
	Vector4(.158,.076,.078,0),Vector4(.192,.085,.084,0),
	Vector4(.23,.082,.084,0),Vector4(.268,.04,.045,0)]
const TRIM=Color("23261f")
const FATIGUES=Color("535944")
const WEBBING=Color("353b2e")
const GLOVE=Color("2d3033")
const LEATHER=Color("1b1e21")
const SOLE=Color("0d1012")
static var boots:Dictionary={}
static var palms:Dictionary={}

static func dress(g:G,pattern:Array,lo:float,hi:float,rows:int,around:int,length:float,part:int)->void:
	for row in rows:
		for j in around:
			var level:=lerpf(lo,hi,(row+g.rng.randf_range(.03,.97))/rows)
			var a:=TAU*(j+g.rng.randf_range(-.42,.42))/around+row*2.4
			var section:=1
			while section<pattern.size()-1 and level>pattern[section].x:section+=1
			var r0:Vector4=pattern[section-1]
			var r1:Vector4=pattern[section]
			var ring:=r0.lerp(r1,inverse_lerp(r0.x,r1.x,level))
			var out:=Vector3(cos(a),0,sin(a))
			var side:=Vector3(-sin(a),0,cos(a))
			var root:=Vector3(ring.y*out.x,level,ring.w+out.z*ring.z)+out*.005
			var hang:=Vector3.DOWN+out*.055
			var reach:=length
			match part:
				0:
					# Bridge the recessed waist and stand clear of the pack and vest.
					var waist:=1.-smoothstep(-.21,-.06,level)
					root.x=out.x*maxf(ring.y+.011,waist*.217)
					if out.z>0.:
						reach*=1.12
						root.z=ring.w+out.z*maxf(.161,ring.z+.073*(1.-smoothstep(.16,.293,level)))
					else:
						root.z=ring.w+out.z*maxf(.163,ring.z+.071*(1.-smoothstep(.112,.242,level)))
					if level<-.11:hang+=out*.26
					if level>.235:hang+=out*.43
				1:
					if out.z<-.64:reach*=.86
					if level>.101:hang+=out*.60
					if level>.089 and out.z>-.43 and (j+row)%3==0:
						g.sprig(root,out,side,.106)
					if level<-.072:reach*=.8
				2,4:
					root+=out*(.016+.026*maxf(0.,out.z)*smoothstep(.05,.13,-level))
				3,5:
					root+=out*.009
					reach*=lerpf(.53,1.,smoothstep(-.135,-.02,level))
				6,8:
					root+=out*(.011+.026*absf(out.x)*(1.-smoothstep(.075,.133,absf(level-.025))))
				7,9:
					root+=out*(.014+.034*maxf(-out.z,0.)*smoothstep(.084,.146,level))
					if level<0.:reach*=.86
			g.knot(root,out,side,hang,reach)
			if part!=1:
				var sweep:=hang+side*.25*sin(3.*a+level*18.)
				var size:=clampf(reach*.88,.062,.158)
				g.spray(root+out*.006,out,side,sweep,size,part in [3,5])
				# Fill the top of each joint as it opens during a stride.
				if row==rows-1 and part>=2:
					g.spray(root,out,side,Vector3.UP+out*.55,size*.74,true)
			if (j+row*3+part)%5==0 and (part!=1 or out.z>-.41) and part not in [3,5]:
				g.sprig(root,out,side,reach*.73)

# The coat is cut at the waist. The skirt stays with the hips and the upper part
# with the chest, tucked a little inside it, so the back can bend and twist.
const WAIST=-.125
# Middle of each piece on the coat pattern.
const CHEST_AT=.10
const SKIRT_AT=-.2125
static func skirt(f:F,g:G,cloth:Color,trim:Color)->void:
	f.finish=F.RIPSTOP
	f.loft(JACKET.slice(0,8)+[Vector4(-.092,.15,.11,.017)],cloth,32,.046)
	f.finish=F.CANVAS
	f.loft([Vector4(-.224,.187,.14,.012),Vector4(-.218,.194,.143,.012),Vector4(-.166,.184,.14,.012),Vector4(-.162,.175,.132,.012)],trim)
	f.add("box",Vector3(0,-.195,-.136),Vector3(.088,.05,.019),TRIM)
	f.add("box",Vector3(0,-.195,-.147),Vector3(.046,.027,.005),trim)
	for sx in [-1.,1.]:f.add("box",Vector3(sx*.18,-.19,.021),Vector3(.061,.119,.127),trim)
	dress(g,JACKET,-.321,-.115,4,36,.169,0)
	# The underside of the jacket tilts into view when the hips fold.
	# Wrap the hem under the seat and overlap the tops of the trousers.
	for i in 35:
		var a:=lerpf(-.35,PI+.35,i/34.)
		var out:=Vector3(cos(a),0.,sin(a))
		var side:=Vector3(-out.z,0.,out.x)
		var p:=Vector3(.192*out.x,-.327,.019+.153*out.z)
		g.spray(p,out,side,Vector3.DOWN+out*.44,.164)
		g.spray(p,Vector3.DOWN,side,Vector3.DOWN*.52-out,.139)
		if i%2==0:g.knot(p,out,side,Vector3.DOWN+out*.53,.16)

static func jacket(f:F,g:G,cloth:Color,trim:Color)->void:
	f.finish=F.RIPSTOP
	f.loft([Vector4(-.225,.10,.08,.014),Vector4(-.205,.158,.110,.012),Vector4(-.154,.160,.118,.01)]+JACKET.slice(6),cloth,32,.046)
	# High stand collar, front placket and low-profile load-bearing vest.
	f.loft([Vector4(.258,.145,.121,.004),Vector4(.32,.123,.116,0),Vector4(.378,.116,.117,0)],trim,24,.033)
	f.finish=F.CANVAS
	f.loft([Vector4(-.125,.187,.142,.008),Vector4(.033,.214,.157,.008),
		Vector4(.157,.229,.163,.006),Vector4(.246,.227,.146,.003)],trim,28,.012)
	f.add("box",Vector3(0,.172,-.156),Vector3(.017,.155,.009),TRIM)
	for band in 3:
		for i in 6:
			var x:float=(i-2.5)*.051
			f.add("box",Vector3(x,.076+.031*band,-.157+.001*band+x*x*1.82),
				Vector3(.046,.022,.012),cloth,Basis(Vector3.UP,-x*3.5))
	f.finish=F.CANVAS
	f.add("round",Vector3(0,.056,.133),Vector3(.352,.445,.14),trim)
	for sx in [-1.,1.]:
		# Shoulder webbing follows the upper chest, with stitched pouch flaps.
		f.add("box",Vector3(sx*.123,.152,-.127),Vector3(.049,.255,.027),trim,Basis(Vector3.FORWARD,-sx*.18))
		f.add("box",Vector3(sx*.113,.095,-.146),Vector3(.058,.052,.013),TRIM)
		f.add("box",Vector3(sx*.113,.095,-.154),Vector3(.032,.026,.006),trim)
		f.add("box",Vector3(sx*.103,.06,.183),Vector3(.039,.294,.021),trim)
		for j in 2:
			var x:float=sx*(.047+.086*j)
			var z:float=-.14+.029*j
			var pouch:=Basis(Vector3.UP,-sx*.23)
			f.add("box",Vector3(x,-.05,z),Vector3(.082,.142,.062),cloth,pouch)
			f.add("box",Vector3(x,-.015,z-.032),Vector3(.082,.062,.015),trim,pouch)
			f.add("box",Vector3(x,-.052,z-.043),Vector3(.021,.062,.009),cloth,pouch)
			f.add("box",Vector3(x,-.048,z-.05),Vector3(.025,.024,.009),TRIM,pouch)
	dress(g,JACKET,-.150,.324,8,36,.169,0)
	# Irregular second mantle bridges the neck and upper arms.
	for j in 42:
		var a:=TAU*j/42.
		var out:=Vector3(cos(a),0,sin(a))
		var p:=Vector3(.209*out.x,.283+g.rng.randf_range(-.012,.008),.117*out.z)
		var side:=Vector3(-out.z,0,out.x)
		g.knot(p,out,side,Vector3.DOWN+out*.72,.176)
		if j%3==0:g.sprig(p,out,side,.132)

# A continuous layer of dyed netting backs the foliage, even at distance.
static func hood(f:F,g:G,cloth:Color)->void:
	f.finish=F.NET
	f.loft(COWL,cloth,32,.062)
	dress(g,COWL,-.152,.167,7,21,.151,1)
	# Continuous scalloped skirt, longer at the nape. The same suit seed
	# controls the foliage, with no changes to the jacket or rifle knots.
	for row in 2:
		for j in 28:
			var a:=lerpf(-.93,PI+.93,(j+row*.5)/28.)
			var out:=Vector3(cos(a),0,sin(a))
			var side:=Vector3(-out.z,0,out.x)
			var anchor:=out*(.127+.017*row)+Vector3(0,.013-.117*row,.011)
			var drop:=Vector3.DOWN+out*(.34+.16*row)
			g.knot(anchor,out,side,drop,.188+.035*maxf(out.z,0.)-.039*row)
			if j%4==0:g.sprig(anchor,out,side,.121)
	for j in 19:
		var angle:=j*2.4
		var r:=.021+.082*sqrt(j/19.)
		var out:=Vector3(cos(angle),.38,sin(angle)).normalized()
		var root:=Vector3(r*out.x,.166-.044*pow(r/.103,2.),r*out.z)
		var side:=Vector3(-out.z,0,out.x)
		g.knot(root,out,side,out+Vector3.DOWN*.55,.099)
		if j%2==0:g.sprig(root,out,side,g.rng.randf_range(.07,.116))
	# Stagger the ties along the curved front of the hood. The upper rows
	# overlap the lower ones, with no straight edge across the face.
	for row in 5:
		var ring:Vector4=COWL[7-row]
		for j in 19:
			var a:=1.17*(j-9.+.45*(row%2)+g.rng.randf_range(-.31,.31))/9.
			var out:=Vector3(sin(a),0.,-cos(a))
			var side:=Vector3(-out.z,0.,out.x)
			var root:=Vector3(ring.y*out.x,ring.x+g.rng.randf_range(-.013,.013),ring.w+ring.z*out.z)+out*.009
			var drape:=Vector3.DOWN+out*(.36 if row==0 else .025)+side*(.18*sin(a*4.+row))
			var length:=.136+.022*sin(a*6.+row*1.8)
			g.knot(root,out,side,drape,length)
			if (j+row*2)%5==0:g.sprig(root,out,side,g.rng.randf_range(.06,.097))
	cover_crown(g)
	for j in 44:
		var a:=j*2.4
		var out:=Vector3(cos(a),0.,sin(a))
		var root:=Vector3(out.x*.133,g.rng.randf_range(-.098,.092),out.z*.176)
		g.spray(root,out,Vector3(-out.z,0.,out.x),Vector3.DOWN+out*.32,.114)

static func cover_crown(g:G)->void:
	if g.yarn:
		# Locks start at the top of the head and pour over the dome on all sides.
		for i in 58:
			var angle:=i*2.39996
			var out:=Vector3(cos(angle),0.,sin(angle))
			var r:=.098*sqrt((i+.3)/58.)
			var root:=Vector3(out.x*r,.176-3.3*r*r,.009+out.z*r*1.22)
			var slope:=clampf(r/.105,0.,1.)
			var fall:=(out*(1.05-.75*slope)+Vector3.DOWN*(.12+.95*slope)).normalized()
			var normal:=(Vector3.UP*(1.1-.7*slope)+out*(.25+slope)).normalized()
			g.lock(root,normal,Vector3(-out.z,0.,out.x),fall,.115,false)
		return
	# Lay broad strips across the centre before tying down loose ends.
	# Keep the crossings on the distant mesh as well as the close one.
	var centre:=Vector3(0.,.171,.009)
	for i in 32:
		var angle:=i*2.4+g.rng.randf_range(-.24,.24)
		var along:=Vector3(cos(angle),0.,sin(angle))
		var side:=Vector3(-along.z,0.,along.x)
		var r:=g.rng.randf_range(.038,.079)
		var root:=centre-along*r+side*g.rng.randf_range(-.031,.031)
		root.y-=2.3*r*r
		var delta:=along*(r+g.rng.randf_range(.048,.104))+side*g.rng.randf_range(-.04,.04)
		delta.y=centre.y-root.y+g.rng.randf_range(-.006,.018)
		var tile:int=G.MIX[g.cut][g.rng.randi_range(0,9)] if i%3 else i%4
		var dye:=K.tint(g.skin,g.rng.randi_range(1,3))
		g.strand(tile,root,delta,side*g.rng.randf_range(.022,.038),Vector3.UP,dye,.57,true)
	# Scatter low tufts over the crossings and blend into the downward fringe.
	for i in 34:
		var angle:=i*2.4
		var out:=Vector3(cos(angle),0.,sin(angle))
		var side:=Vector3(-out.z,0.,out.x)
		var r:=.082*sqrt(i/34.)
		var root:=centre+out*r-Vector3.UP*(2.1*r*r)
		var normal:=(out+Vector3.UP*.64).normalized()
		g.knot(root,normal,side,out+Vector3.DOWN*(.22+r*5.),g.rng.randf_range(.073,.117))
		if i%4==1:g.sprig(root,normal,side,g.rng.randf_range(.060,.088))
	# Comb the uppermost tips across the part, rather than out from a hub.
	for i in 16:
		var side:=1. if i%2 else -1.
		var z:=g.rng.randf_range(-.056,.09)
		var root:=centre+Vector3(side*.041,-.004-z*z*1.4,z)
		var sweep:=Vector3(-side,.18,g.rng.randf_range(-.48,.53)).normalized()
		var normal:=(Vector3.UP+sweep*.51).normalized()
		g.knot(root,normal,Vector3.UP.cross(sweep),sweep+Vector3.DOWN*.16,.114)

static func limb(f:F,g:G,cloth:Color,trim:Color,j:int)->void:
	var side:=1. if j in [4,5,8,9] else -1.
	f.finish=F.RIPSTOP
	if j in [2,4]:
		f.loft(SLEEVE,cloth,20,.055)
		f.add("round",Vector3(0,-.146,.048),Vector3(.139,.159,.072),trim)
		f.finish=F.CANVAS
		f.add("box",Vector3(.082*side,.063,0),Vector3(.027,.126,.106),trim)
		f.add("box",Vector3(.098*side,.104,0),Vector3(.009,.037,.112),cloth)
		f.finish=F.POLYMER
		f.add("round",Vector3(0,-.133,.072),Vector3(.104,.106,.046),TRIM)
		dress(g,SLEEVE,-.171,.203,7,15,.124,j)
	elif j in [3,5]:
		f.loft(LOWER,cloth,20,.056)
		f.rod(Vector3(0,-.169,0),Vector3(0,-.119,0),.116,trim)
		f.add("box",Vector3(.057*side,-.139,0),Vector3(.009,.028,.042),TRIM)
		f.finish=F.CANVAS
		f.rod(Vector3(0,-.172,0),Vector3(0,-.151,0),.118,TRIM)
		dress(g,LOWER,-.151,.169,7,14,.102,j)
	elif j in [6,8]:
		f.loft(TROUSERS,cloth,22,.045)
		f.add("box",Vector3(side*.1,.028,.001),Vector3(.051,.166,.136),trim)
		f.add("box",Vector3(side*.126,.073,.001),Vector3(.015,.067,.147),cloth)
		f.rod(Vector3(0,-.169,0),Vector3(0,-.138,0),.179,trim)
		f.finish=F.CANVAS
		for dz in [-.042,.042]:
			f.add("box",Vector3(side*.129,.032,dz),Vector3(.01,.083,.018),trim)
			f.add("ball",Vector3(side*.139,.058,dz),Vector3(.009,.016,.016),TRIM)
		dress(g,TROUSERS,-.213,.233,8,17,.151,j)
	else:
		f.loft(GAITER,cloth,22,.052)
		f.rod(Vector3(0,.102,.008),Vector3(0,.136,.008),.19,trim)
		f.add("round",Vector3(0,.185,-.063),Vector3(.165,.187,.085),trim)
		f.finish=F.POLYMER
		f.add("round",Vector3(0,.185,-.08),Vector3(.14,.143,.064),trim.darkened(.24))
		for i in 3:
			f.add("round",Vector3(0,.15+i*.028,-.109),Vector3(.095,.015,.012),trim)
		f.finish=F.CANVAS
		f.rod(Vector3(0,-.167,0),Vector3(0,-.143,0),.146,trim)
		dress(g,GAITER,-.179,.238,8,16,.142,j)

static func piece(j:int,skin:int)->Mesh:
	var f:=F.new()
	var g:=G.new(skin,j)
	if j==0:
		jacket(f,g,FATIGUES,WEBBING)
		centre(f,g,CHEST_AT)
	elif j==10:
		skirt(f,g,FATIGUES,WEBBING)
		centre(f,g,SKIRT_AT)
	elif j==1:hood(f,g,K.tint(skin,1).lerp(K.tint(skin,2),.42).darkened(.12))
	else:limb(f,g,FATIGUES,WEBBING,j)
	return g.finish(cut(f,skin))

static func centre(f:F,g:G,at:float)->void:
	for i in f.positions.size():f.positions[i].y-=at
	for i in g.pos.size():g.pos[i].y-=at

# Field glasses, eyecups toward +Z, held up while a hunter looks through them.
static func field_glasses()->Mesh:
	if boots.has("glass"):return boots["glass"]
	var f:=F.new()
	for sx in [-1.,1.]:
		var at:=Vector2(.036*sx,0.)
		f.finish=F.RUBBER
		f.lathe([Vector2(.066,.012),Vector2(.066,.019),Vector2(.045,.0185),Vector2(.040,.022),Vector2(.004,.026),Vector2(-.030,.028),Vector2(-.066,.031),Vector2(-.070,.029),Vector2(-.070,.024),Vector2(-.062,.0235)],at,TRIM,18)
		f.finish=F.LENS
		f.add("round",Vector3(at.x,0.,-.061),Vector3(.046,.046,.006),Color(.3,.3,.3))
	f.finish=F.POLYMER
	f.add("box",Vector3(0,.004,-.004),Vector3(.052,.018,.062),TRIM)
	f.rod(Vector3(0,.018,-.024),Vector3(0,.018,.016),.014,LEATHER)
	boots["glass"]=f.bake(F.fabric())
	return boots["glass"]

static func cut(f:F,skin:int)->Mesh:
	if K.plain(skin):f.dye(skin)
	return f.bake(F.fabric(K.plain(skin)))

static func boot(skin:int)->Mesh:
	if boots.has(skin):return boots[skin]
	var f:=F.new()
	var upper:=LEATHER
	f.finish=F.RUBBER
	f.loft([Vector4(-.111,.001,.001,-.07),Vector4(-.11,.065,.149,-.07),
		Vector4(-.101,.07,.157,-.07),Vector4(-.081,.07,.158,-.07),
		Vector4(-.074,.065,.152,-.07),Vector4(-.07,.001,.001,-.07)],SOLE)
	for j in 10:
		f.add("box",Vector3(0,-.11,.047-j*.026),Vector3(.096 if j<8 else .081,.012,.018),SOLE)
	f.finish=F.LEATHER
	f.loft([Vector4(-.081,.065,.154,-.07),Vector4(-.059,.065,.152,-.07),
		Vector4(-.036,.063,.141,-.061),Vector4(-.025,.061,.105,-.033),
		Vector4(.017,.06,.083,-.009),Vector4(.076,.066,.07,0),
		Vector4(.122,.071,.074,.001),Vector4(.146,.059,.065,0)],upper,24,.019)
	f.finish=F.RUBBER
	f.add("round",Vector3(0,-.059,-.156),Vector3(.119,.061,.133),upper.darkened(.3))
	f.rod(Vector3(0,.086,0),Vector3(0,.116,0),.15,SOLE)
	f.add("round",Vector3(0,-.024,.046),Vector3(.123,.121,.086),SOLE)
	f.finish=F.CANVAS
	f.add("round",Vector3(0,.042,-.067),Vector3(.088,.144,.042),GLOVE,Basis(Vector3.RIGHT,.23))
	for j in 6:
		var p:=Vector3(.036,-.014+j*.020,-.110+sqrt(j)*.016)
		for sx in [-1.,1.]:
			var eye:=p*Vector3(sx,1,1)
			f.finish=F.ANODIZED
			f.add("ball",eye,Vector3(.012,.012,.009),Color("323539"))
			f.finish=F.CANVAS
			if j<5:
				f.rod(eye,Vector3(-eye.x,eye.y+.02,-.110+sqrt(j+1)*.016),.005,Color("33363a"))
	# Fit foliage to the boot itself so it follows the ankle in prone poses.
	var g:=G.new(skin,28)
	for row in 4:
		for j in 15:
			var angle:=TAU*(j+.45*row)/15.
			var out:=Vector3(cos(angle),0.,sin(angle))
			var side:=Vector3(-out.z,0.,out.x)
			var p:=Vector3(out.x*.072,.117-.042*row,out.z*(.079+.018*row)-.018*row)
			var hang:=Vector3.DOWN+out*.27+Vector3.FORWARD*.36*maxf(0.,-out.z)
			g.spray(p,out,side,hang,.101-.006*row,true)
	for row in 4:
		for j in 6:
			var p:=Vector3((j-2.5)*.021,.055-.026*row,-.071-.036*row)
			g.spray(p,Vector3.UP,Vector3.RIGHT,Vector3.FORWARD+Vector3.DOWN*.86,.083,true)
	for i in g.pos.size():
		var p:=g.pos[i]
		p.y=maxf(p.y,-.09)
		g.pos[i]=p
	boots[skin]=g.finish(cut(f,skin))
	return boots[skin]

# The fingers uncurl from the stock when the arm goes limp.
static func relaxed_hand(skin:int,side:int)->Mesh:
	var key:=skin*2+int(side>0)
	if palms.has(key):return palms[key]
	var f:=F.new()
	var cloth:=GLOVE
	f.finish=F.CANVAS
	f.add("round",Vector3(0,-.041,0),Vector3(.089,.122,.069),cloth)
	f.add("round",Vector3(.042*side,-.056,-.019),Vector3(.034,.087,.037),cloth,Basis(Vector3.RIGHT,.51))
	for i in 4:
		var x:float=(i-1.5)*.02*side
		var length:float=[.062,.079,.086,.078][i]
		f.add("round",Vector3(x,-.104,-.009),Vector3(.023,length,.031),cloth,Basis(Vector3.RIGHT,.48))
		f.finish=F.RUBBER
		f.add("ball",Vector3(x,-.075,.019),Vector3(.018,.033,.015),LEATHER)
		f.add("ball",Vector3(x,-.108-.37*length,-.032),Vector3(.021,.026,.041),LEATHER)
		f.finish=F.CANVAS
	var g:=G.new(skin,37+side)
	for i in 12:
		var p:=Vector3((i%4-1.5)*.018,-.007-.023*(i/4),.027)
		g.spray(p,Vector3.BACK,Vector3.RIGHT,Vector3.DOWN,.055,true)
	palms[key]=g.finish(cut(f,skin))
	return palms[key]
