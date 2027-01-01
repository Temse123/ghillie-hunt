class_name HuntWire
extends RefCounted
# Packs what others need to know about a hunter into few bytes. The hunter's own
# PC still gets every number in full, because it replays its moves from them.
const SIZE=49
const AIR=1
const RUN=2
const AIM=4
const LEAP=8
const OUT=16
const GLASS=32

static func byte(v:float,scale:float)->int:return clampi(roundi(v*scale),0,255)
static func short(v:float,scale:float)->int:return clampi(roundi(v*scale),-32768,32767)
static func turn(v:float)->int:return roundi(wrapf(v,-PI,PI)/PI*32767.)

static func pack(into:PackedByteArray,p)->void:
	var o:=into.size()
	into.resize(o+SIZE)
	into.encode_s32(o,p.pid)
	into.encode_u16(o+4,p.life&0xffff)
	for i in 3:
		# The field is at most 512 m wide, so this is a grid of 12 mm.
		into.encode_s16(o+6+i*2,short(p.position[i],80.))
		into.encode_s16(o+12+i*2,short(p.velocity[i],400.))
	into.encode_s16(o+18,turn(p.yaw));into.encode_s16(o+20,short(p.pitch,16000.))
	into.encode_u16(o+22,AIR*int(p.air)|RUN*int(p.running)|AIM*int(p.aiming)|LEAP*int(p.last_jump)|OUT*int(p.out)|GLASS*int(p.glass)|clampi(p.stance,0,3)<<6|clampi(p.team,0,3)<<8|clampi(p.hp,0,7)<<10|clampi(p.optic,0,3)<<13)
	into.encode_s16(o+24,clampi(p.score,-32768,32767));into.encode_u16(o+26,clampi(p.falls,0,65535))
	var n:=o+28
	for v in [byte(p.sliding,100.),byte(p.slide_lock,100.),byte(p.energy,255.),byte(p.breath+1.,127.),byte(p.respawn,8.),byte(p.protection,40.),clampi(p.magazine,0,255),byte(p.bolt,100.),byte(p.reload,50.),byte(p.danger,40.),p.gun,p.suit,p.wrap,byte(p.posture,100.),byte(p.brace,255.),byte(p.heart,200.),clampi(roundi(p.slope*80.)+128,0,255),byte(p.lag,.25)]:
		into[n]=v;n+=1
	into.encode_u16(n,p.build);n+=2
	# One byte to spare, so a damaged or foreign packet can be told apart.
	into[n]=0x5a

# Every hunter in the packet, as pid to the same list `Hunter.packet` makes, with
# the connection delay added near the end.
static func unpack(data:PackedByteArray)->Dictionary:
	var all:={}
	if data.size()%SIZE!=0:return all
	for o in range(0,data.size(),SIZE):
		if data[o+SIZE-1]!=0x5a:return {}
		var b:=data.decode_u16(o+22)
		var a:=PackedFloat32Array()
		a.resize(41)
		a[0]=data.decode_u16(o+4);a[1]=0
		for i in 3:
			a[2+i]=data.decode_s16(o+6+i*2)/80.
			a[5+i]=data.decode_s16(o+12+i*2)/400.
		a[8]=data.decode_s16(o+18)/32767.*PI;a[9]=data.decode_s16(o+20)/16000.
		a[10]=b>>6&3
		a[11]=data[o+28]/100.;a[12]=data[o+29]/100.
		a[13]=int(b&AIR>0);a[14]=int(b&RUN>0);a[15]=int(b&AIM>0);a[18]=int(b&LEAP>0)
		a[16]=data[o+30]/255.;a[17]=data[o+31]/127.-1.
		a[19]=b>>10&7;a[20]=data[o+32]/8.;a[21]=data[o+33]/40.;a[22]=data[o+34]
		a[23]=data[o+35]/100.;a[24]=data[o+36]/50.
		a[25]=data.decode_s16(o+24);a[26]=data.decode_u16(o+26)
		a[27]=b>>8&3;a[28]=int(b&OUT>0);a[29]=data[o+37]/40.
		a[30]=data[o+38];a[31]=data[o+39];a[32]=data[o+40]
		a[33]=data[o+41]/100.;a[34]=int(b&GLASS>0)
		a[35]=data[o+42]/255.;a[36]=data[o+43]/200.
		a[37]=b>>13&3;a[38]=(data[o+44]-128)/80.;a[39]=data[o+45]*4.;a[40]=data.decode_u16(o+46)
		all[data.decode_s32(o)]=a
	return all
