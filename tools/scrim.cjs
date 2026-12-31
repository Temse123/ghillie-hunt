// Offline alpha atlas for the ghillie shader. Run from the project root with pngjs.
// One 512px cell per knot. Roots are at the top, so gravity can bend each strip.
const { PNG } = require('pngjs')
const fs = require('node:fs')
const dir = 'assets/pbr/'
let seed = 5213801
const random = () => (seed = Math.imul(seed,1664525)+1013904223>>>0)/4294967296
const between = (a,b) => a+(b-a)*random()
const output = new PNG({width:2048,height:2048})
let slot=0
function ink(x,y,c,alpha=255) {
 x=Math.round(x); y=Math.round(y)
 if(x<3||x>=509||y<3||y>=509||alpha<12)return
 const off=4*((slot%4)*512+x+((slot>>2)*512+y)*2048)
 const v=Math.max(0,Math.min(255,c))
 output.data[off]=output.data[off+1]=output.data[off+2]=v
 output.data[off+3]=alpha
}
function stroke(x,y,r,c){
 for(let dx=-Math.ceil(r);dx<=r;dx++)ink(x+dx,y,c*(1-.21*dx/r))
}
function cord(at,w,length,tone,wave) {
 const phase=between(0,6.28),drift=between(-1,1)
 const start=between(-11,6)
 const f=between(5,14)
 for(let y=3;y<length;y++) {
  const t=y/length
  const off=wave*(Math.sin(t*f+phase)*.58+Math.sin(t*29+phase)*.13+drift*t)*(.25+.75*t)
  const x=at(y/512)+off+start*(1-t)
  stroke(x,y,w*(1-.56*t)+.35,tone*between(.73,1.08))
  if(random()<.029)for(let i=0;i<15;i++)ink(x+i*.49*drift,y+i,tone*.75)
 }
}
// Knotted jute hanks, each with several flyaway strands.
for(slot=0;slot<4;slot++){
 for(let j=0;j<6;j++){
  const pos=between(138,367),len=between(369,496),b=between(-88,88)
  const tone=between(108,213),phase=between(0,6.28)
  for(let k=0;k<18;k++){
   const dx=between(-43,43)
   cord(t=>256+(pos-256)*(.41+t*.6)+b*t+dx+Math.sin(phase+t*9)*20,between(1.5,4.5),len*between(.68,1.02),tone*between(.64,1.28),between(7,28))
  }
 }
}
// Torn, loosely woven cloth. Uneven warp ends and gaps along the weft.
for(;slot<8;slot++){
 const count=slot===6?4:3
 for(let i=0;i<count;i++){
  const width=between(77,142),length=between(355,468)
  const dx=(i-(count-1)*.5)*107,tilt=between(-56,56),tone=between(120,215)
  const x=t=>256+dx*(.74+.47*t)+tilt*t+18*Math.sin(i+t*11)
  for(let j=-width*.5;j<width*.5;j+=2.7){
   const edge=Math.abs(j*2/width)
   let len=length+27*Math.sin(j*.143)+between(-44,29)-edge*24
   for(let y=4;y<len;y++){
    const t=y/512, fray=Math.min(1,5*Math.max(0,t-.6))
    if(Math.sin(y*.077+j*.038)+.25*random()>2.04-edge)continue
    const weave=Math.sin(j*.91+y*.045)*Math.cos(y*.85)
    const c=tone*between(.75,1.09)*(1+.18*weave+.19*Math.sin(t*11+i))
    stroke(x(t)+j*(.93+.12*Math.cos(t*13))+fray*7*Math.sin(t*27+j),y,1.47,c)
   }
  }
  for(let j=0;j<11;j++){
   let edge=between(-.61,.61)*width
   cord(t=>x(t)+edge,between(.9,1.9),length*between(.73,1.09),tone*.77,17)
  }
 }
}
// Reeds and dry oat heads.
for(;slot<10;slot++){
 for(let j=0;j<13;j++){
  const pos=between(-133,133),lean=between(-115,115),height=between(328,494),tone=between(128,214),w=between(2,8)
  for(let y=5;y<height;y++){
   const t=y/height, x=256+pos*(.55+t*.52)+lean*t*t
   stroke(x,y,Math.max(1,w*(1-t*t)),tone*between(.8,1.14))
   if(slot===9&&t>.7&&y%7===0)for(let k=0;k<22;k++)stroke(x+k*.6*(y%2?-1:1),y+k*.9,2,tone*1.19)
  }
 }
}
const read=(id,channel)=>PNG.sync.read(fs.readFileSync(dir+'LeafSet'+id+'_2K-PNG_'+channel+'.png'))
const elm=[read('005','Color'),read('005','Opacity')]
const pine=[read('019','Color'),read('019','Opacity')]
function spray(src,rect,sideways){
 const [a,b,w,h]=rect, [c,m]=src
 for(let y=0;y<502;y++)for(let x=0;x<502;x++){
  let u=x/502, v=1-y/502
  const i=4*(Math.floor((a+w*(sideways?v:u))*c.width)+c.width*Math.floor((b+h*(sideways?u:v))*c.height))
  ink(x+5,y+5,32+c.data[i]*.34+c.data[i+1]*.89,m.data[i])
 }
}
spray(elm,[0,0,.419,1],false);slot++
spray(elm,[.433,.083,.251,.738],false);slot++
spray(pine,[.035,.632,.92,.352],true);slot++
spray(pine,[.062,.30,.85,.326],true);slot++
// Diagonal cord net with faded intersections and irregular torn hem.
for(;slot<16;slot++){
 for(let i=-9;i<11;i++)for(let side of [-1,1]){
  const stop=between(372,507)
  for(let y=4;y<stop;y++){
   const x=256+i*69+side*y*.86+9*Math.sin(y*.024)
   stroke(x,y,slot===14?5.6:3.8,165+31*Math.sin(y*.96+i))
  }
 }
}
fs.writeFileSync(dir+'scrim.png',PNG.sync.write(output))
