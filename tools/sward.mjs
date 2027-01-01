// Adds eight grass and weed tiles and four of the yellow crop below the eight that
// foliage.py draws.
//   node tools/sward.mjs [preview folder]
// Rows 1 and 2 of meadow.png and meadow_n.png stay as they are; rows 3 to 5 are drawn anew:
//  8 fine fescue   9 broad meadow grass  10 arching sedge   11 meadow weeds
// 12 feather grass 13 wood-rush, moss    14 broken old hay  15 umbels and thistle
// 16 crop in bloom 17 crop, younger     18 crop in pod      19 crop, green and dry
// Every tile is drawn as dense, height for height, as the four older grass tiles are
// together, so swapping one for another neither opens the cover nor closes it.
import fs from 'node:fs';import zlib from 'node:zlib';import path from 'node:path';import {fileURLToPath} from 'node:url';
const ROOT=path.join(path.dirname(fileURLToPath(import.meta.url)),'..','assets','pbr');
const TAU=Math.PI*2,T=1024;let SS=3,N=T*SS;
// How many blades and how many heads and leaves to draw, set by the search below.
let thick=1,rich=1;const few=n=>Math.max(1,Math.round(n*rich));

function readPng(file){
 const b=fs.readFileSync(file);let at=8,w,h,kind;const parts=[];
 while(at<b.length){const n=b.readUInt32BE(at),id=b.toString('latin1',at+4,at+8),d=b.subarray(at+8,at+8+n);
  if(id=='IHDR'){w=d.readUInt32BE(0);h=d.readUInt32BE(4);kind=d[9];if(d[8]!=8||d[12])throw Error('8 bit, not interlaced');}
  if(id=='IDAT')parts.push(d);at+=12+n;}
 const c={2:3,6:4}[kind],raw=zlib.inflateSync(Buffer.concat(parts)),out=Buffer.alloc(w*h*c),s=w*c;
 for(let y=0;y<h;y++){const f=raw[y*(s+1)];for(let x=0;x<s;x++){
  const a=x>=c?out[y*s+x-c]:0,u=y?out[(y-1)*s+x]:0,q=x>=c&&y?out[(y-1)*s+x-c]:0;let p=0;
  if(f==1)p=a;else if(f==2)p=u;else if(f==3)p=(a+u)>>1;else if(f==4){const e=a+u-q,i=Math.abs(e-a),j=Math.abs(e-u),k=Math.abs(e-q);p=i<=j&&i<=k?a:j<=k?u:q;}
  out[y*s+x]=raw[y*(s+1)+1+x]+p;}}
 return {w,h,c,d:out};
}
const TABLE=Array.from({length:256},(_,n)=>{for(let k=0;k<8;k++)n=n&1?0xedb88320^(n>>>1):n>>>1;return n>>>0;});
const crc=b=>{let c=0xffffffff;for(const v of b)c=TABLE[(c^v)&255]^(c>>>8);return (c^0xffffffff)>>>0;};
function writePng(file,{w,h,c,d}){
 const s=w*c,raw=Buffer.alloc(h*(s+1));
 for(let y=0;y<h;y++){raw[y*(s+1)]=2;for(let x=0;x<s;x++)raw[y*(s+1)+1+x]=d[y*s+x]-(y?d[(y-1)*s+x]:0);}
 const chunk=(id,data)=>{const o=Buffer.alloc(12+data.length);o.writeUInt32BE(data.length);o.write(id,4,'latin1');data.copy(o,8);o.writeUInt32BE(crc(o.subarray(4,8+data.length)),8+data.length);return o;};
 const head=Buffer.alloc(13);head.writeUInt32BE(w,0);head.writeUInt32BE(h,4);head[8]=8;head[9]={3:2,4:6}[c];
 fs.writeFileSync(file,Buffer.concat([Buffer.from([137,80,78,71,13,10,26,10]),chunk('IHDR',head),chunk('IDAT',zlib.deflateSync(raw,{level:9})),chunk('IEND',Buffer.alloc(0))]));
}

function dice(seed){let a=seed*2654435761>>>0;const f=()=>{a=(a+0x6d2b79f5)|0;let t=Math.imul(a^(a>>>15),1|a);t=(t+Math.imul(t^(t>>>7),61|t))^t;return ((t^(t>>>14))>>>0)/4294967296;};
 f.in=(a,b)=>a+(b-a)*f();f.pick=l=>l[Math.floor(f()*l.length)];return f;}
const mix=(a,b,t)=>a.map((v,i)=>v+(b[i]-v)*t),dim=(a,k)=>a.map(v=>v*k);

class Sheet{
 constructor(seed){this.r=dice(seed);this.c=new Uint8Array(N*N*3);this.n=new Uint8Array(N*N*2);this.a=new Uint8Array(N*N);}
 poly(pts,col,nx=0,ny=0){
  // Cards stand nearly twice as tall as wide. Flower heads are drawn flattened,
  // so that they come out round.
  if(this.flat!=null)pts=pts.map(([x,y])=>[x,this.flat+(y-this.flat)*(this.tip??.56)]);
  const p=pts.map(([x,y])=>[x*N,y*N]),c=col.map(v=>Math.max(0,Math.min(255,v))),lo=Math.max(0,Math.ceil(Math.min(...p.map(q=>q[1]))-.5)),hi=Math.min(N-1,Math.floor(Math.max(...p.map(q=>q[1]))-.5));
  for(let y=lo;y<=hi;y++){let l=1e9,r=-1e9;const v=y+.5;
   for(let i=0;i<p.length;i++){const a=p[i],b=p[(i+1)%p.length];if((a[1]<=v)==(b[1]<=v))continue;const x=a[0]+(b[0]-a[0])*(v-a[1])/(b[1]-a[1]);if(x<l)l=x;if(x>r)r=x;}
   for(let x=Math.max(0,Math.ceil(l-.5));x<=Math.min(N-1,Math.floor(r-.5));x++){const k=y*N+x;
    this.c[k*3]=c[0];this.c[k*3+1]=c[1];this.c[k*3+2]=c[2];this.n[k*2]=127.5+127.5*nx;this.n[k*2+1]=127.5-127.5*ny;this.a[k]=1;}}
 }
 // Tapered ribbon with a lit and a shaded side. `wide` shapes the width along it.
 ribbon(line,w0,w1,base,tip,round=.55,belly=0,wide=null){
  const m=line.length;
  for(const side of [-1,1])for(let i=0;i<m-1;i++){
   const q=[i,i+1].map(k=>{const a=line[Math.max(k-1,0)],b=line[Math.min(k+1,m-1)],dx=b[0]-a[0],dy=b[1]-a[1],l=Math.hypot(dx,dy)||1,t=k/(m-1);
    const w=wide?wide(t)*w0:(w0+(w1-w0)*t)*(1+belly*Math.sin(Math.PI*t));
    return [line[k],[line[k][0]-dy/l*w*side,line[k][1]+dx/l*w*side],[-dy/l*side,dx/l*side]];});
   const t=(i+.5)/(m-1),lit=side*(q[0][2][0]<0?1:-1)>0?1.08:.85;
   this.poly([q[0][0],q[0][1],q[1][1],q[1][0]],mix(base,tip,t).map(v=>v*lit),q[0][2][0]*round,q[0][2][1]*round);
  }
 }
 done(){
  const c=new Float32Array(T*T*3),n=new Float32Array(T*T*2),a=new Float32Array(T*T);
  for(let y=0;y<N;y++)for(let x=0;x<N;x++){const k=y*N+x;if(!this.a[k])continue;const q=((y/SS)|0)*T+((x/SS)|0);
   a[q]++;for(let i=0;i<3;i++)c[q*3+i]+=this.c[k*3+i];for(let i=0;i<2;i++)n[q*2+i]+=this.n[k*2+i];}
  return {c,n,a};
 }
}
function curve(x,y,ang,length,bend,m=9,power=1){const p=[[x,y]];for(let i=0;i<m-1;i++){ang+=bend*power*((i+1)/(m-1))**(power-1)/(m-1);x+=Math.sin(ang)*length/(m-1);y-=Math.cos(ang)*length/(m-1);p.push([x,y]);}return p;}
function along(line,t){const f=Math.min(.9999,t)*(line.length-1),i=Math.floor(f),u=f-i,a=line[i],b=line[i+1];return [a[0]+(b[0]-a[0])*u,a[1]+(b[1]-a[1])*u,Math.atan2(b[0]-a[0],a[1]-b[1])];}
// The card itself is narrower at the foot, see `foot` in botany.gd.
const inside=l=>l.every(p=>Math.abs(p[0]-.5)<.488*Math.min(1,.64+1.08*(1-p[1]))&&p[1]>.008&&p[1]<1.01);
// Try until the whole thing lies within its tile, so nothing is cut off at an edge.
function fit(make){let l;for(let i=0;i<60;i++){l=make(1-i/75);if(inside(l))return l;}return l.map(([x,y])=>[Math.max(.014,Math.min(.986,x)),Math.max(.01,y)]);}
// Broken: past the crease the blade hangs down.
function kink(line,at,turn){const k=Math.max(2,Math.round(at*(line.length-1))),o=line[k],c=Math.cos(turn),s=Math.sin(turn);
 return line.map((p,i)=>i<=k?p:[o[0]+(p[0]-o[0])*c-(p[1]-o[1])*s,o[1]+(p[0]-o[0])*s+(p[1]-o[1])*c]);}

const OLIVE=[[56,66,36],[116,124,66]],SAGE=[[50,64,44],[104,118,82]],MOSS=[[46,58,28],[92,106,48]],STRAW=[[96,84,54],[150,136,92]],HAY=[[80,68,46],[124,108,74]];
const green=(r,a,b)=>[mix(a[0],b[0],r()),mix(a[1],b[1],r())];
function blades(s,count,o){const r=s.r,list=Array.from({length:Math.round(count*thick)},()=>r()).sort();
 for(const d of list){
  const line0=fit(k=>{const x=.5+r.in(-o.spread,o.spread),lean=(x-.5)*(o.fan??1.1)*k+r.in(-.2,.2)*k;return curve(x,1,lean*.55,r.in(o.low,o.high)*(1-(1-k)*.25),lean*r.in(.5,2)*(o.arch??1)*k+r.in(-.22,.22),14,o.late??1);});
  const cracked=r()<(o.broken??0),line=cracked?fit(()=>kink(line0,r.in(.45,.8),(line0.at(-1)[0]>line0[0][0]?1:-1)*r.in(.9,2.3))):line0;
  let [base,tip]=r()<(o.dry??.15)||cracked?r.pick([STRAW,STRAW,HAY]):green(r,...(o.dye??[OLIVE,MOSS]));
  const lit=.56+.5*d;
  s.ribbon(line,r.in(...o.w),.0006,dim(base,lit*.74),dim(tip,lit*1.04),.5,o.belly??.35);
 }}
function stem(s,low,high,spread=.17,nod=.3,w=.0025){const r=s.r,line=fit(k=>{const x=.5+r.in(-spread,spread),lean=((x-.5)*.9+r.in(-.12,.12))*k;return curve(x,1,lean*.5,r.in(low,high),lean+r.in(-nod,nod)*k,16,2);});
 s.ribbon(line,w,w*.5,[98,98,58],[164,150,100],.5);return line;}
// Flat ellipse, for petals and round leaves.
function petal(s,x,y,ang,len,w,col,m=7){const l=curve(x,y,ang,len,0,m);s.ribbon(l,w,w,dim(col,.8),col,.35,0,t=>Math.sqrt(Math.max(0,1-(2*t-1)**2))+.02);}

// One rape plant: a branching stem, clasping leaves with a midrib, and on every
// branch buds at the tip, open four-petalled flowers round them and pods below.
function rape(s,low,high,stage,dry=0){const r=s.r,g=r.in(.84,1.04),wood=dry?[[112,98,62],[150,134,90]]:[[88,102,62],[122,134,82]],main=fit(k=>{const x=.5+r.in(-.17,.17);return curve(x,1,(x-.5)*.5*k+r.in(-.06,.06),r.in(low,high),r.in(-.16,.16)*k,18,1.5);});
 s.ribbon(main,.0074,.0026,dim(wood[0],g),dim(wood[1],g),.5);
 const leaf=(x,y,a,len,w)=>{const c=dry&&r()<.7?[[104,86,52],[140,118,74]]:r()<.12?[[98,100,54],[130,128,76]]:[[72,90,58],[104,122,78]],l=curve(x,y,a,len,a*r.in(.3,.9),16,1.6),k=r.in(.82,1.04),wave=r.in(0,6);
  s.ribbon(l,w,0,dim(c[0],k),dim(c[1],k),.42,0,t=>(t<.06?.35:Math.sin(Math.PI*Math.min(1,.10+.90*t**.8))**.75)*(1+.13*Math.sin(t*23+wave))+.02);
  s.ribbon(l,.0021,.0007,dim(c[1],1.16*k),dim(c[1],1.1*k),.2);
  for(let j=1;j<6;j++){const [u,v,b]=along(l,.14+j*.13);for(const d of [-1,1])s.ribbon(curve(u,v,b+d*.8,w*.72*(1.05-j*.11),-d*.3,4),.0008,.0005,dim(c[1],1.07*k),dim(c[1],1.02*k),.2);}};
 for(let j=0;j<7;j++){const [x,y,a]=along(main,.10+.088*j+r.in(-.02,.02)),d=j%2?1:-1;leaf(x,y,a+d*r.in(.7,1.15),r.in(.13,.2)*(1.12-.1*j),r.in(.021,.031)*(1.1-.09*j));}
 const flower=(x,y,size)=>{const tone=r.pick([[190,166,72],[200,176,84],[182,158,66],[196,176,98]]),q=r.in(.88,1.05),turn=r.in(0,1.5);s.flat=y;s.tip=r.in(.36,.62);
  for(let k=0;k<4;k++){const a=turn+k*TAU/4;petal(s,x+Math.sin(a)*size*.16,y-Math.cos(a)*size*.16,a,size,size*.36,dim(tone,q*r.in(.93,1.04)),7);}
  petal(s,x,y+size*.14,0,size*.28,size*.13,[136,138,58],4);s.flat=null;s.tip=null;};
 const raceme=(line,from,n)=>{
  if(stage>0)for(let j=0;j<12*stage;j++){const t=from+(.80-from)*j/(12*stage),[x,y,a]=along(line,t),d=j%2?1:-1,c=dry?[150,128,82]:r.pick([[106,122,66],[120,130,72]]),l=curve(x,y,a+d*r.in(.6,.95),r.in(.042,.07),-d*.55,7);s.ribbon(l,.0024,.0008,dim(c,.84),c,.5,.3);}
  for(let j=0;j<n;j++){const t=.985-.17*(j/n)**.8,[x,y,a]=along(line,t),b=r.in(-1.45,1.45),out=.010+.030*(j/n),u=x+Math.sin(a+b)*out,v=y-Math.cos(a+b)*out*.6;s.ribbon([[x,y],[u,v]],.0011,.0009,[108,120,62],[124,132,70]);flower(u,v,r.in(.0125,.0185)*(.72+.34*j/n));}
  const [x,y,a]=along(line,1);if(!dry)for(let j=0;j<9;j++)petal(s,x+r.in(-.010,.010),y+r.in(-.010,.006),a+r.in(-.5,.5),.0098,.0028,dim(r.pick([[138,142,62],[156,150,66],[122,134,60]]),r.in(.85,1.04)),5);};
 for(let j=0;j<4;j++){const [x,y,a]=along(main,.56+.095*j),d=j%2?1:-1,len=r.in(.17,.3)*(1.1-.12*j),l=fit(k=>curve(x,y,a+d*r.in(.42,.7)*k,len*k,-d*r.in(.25,.55),9));s.ribbon(l,.0034,.0017,dim(wood[0],g),dim(wood[1],g),.5);leaf(x,y,a+d*.95,r.in(.05,.085),.0085);raceme(l,.35,Math.round(r.in(8,13)*(1-stage*.62)*(dry?0:1)));}
 raceme(main,.74,Math.round(r.in(15,21)*(1-stage*.62)*(dry?0:1)));}
const DRAW={
 fescue(s){const r=s.r;blades(s,118,{spread:.25,low:.4,high:.9,w:[.0026,.0046],dry:.26,arch:1.7,late:1.8,dye:[OLIVE,SAGE],broken:.05});
  for(let i=0;i<few(13);i++){const l=stem(s,.74,.95,.2,.5,.0019);
   for(let j=0;j<26;j++){const t=.66+.33*j/26,[x,y,a]=along(l,t),d=j%2?1:-1,g=r.in(.76,1.1),len=r.in(.02,.055)*(1.2-(t-.66)*2.2);
    const q=curve(x,y,a+d*r.in(.3,.8),len,-d*.4,4);s.ribbon(q,.0011,.0006,dim([128,96,72],g),dim([168,128,98],g));
    petal(s,q[3][0],q[3][1],a+d*.4,.015,.0024,dim([146,116,90],g),4);}}},
 broad(s){const r=s.r;blades(s,42,{spread:.23,low:.5,high:.99,w:[.0066,.0118],dry:.13,arch:1.25,late:2.6,dye:[OLIVE,MOSS],broken:.13,belly:.25});
  for(let i=0;i<few(6);i++){const l=stem(s,.76,.95,.16,.2,.003);
   for(let j=0;j<6;j++){const [x,y,a]=along(l,.74+.25*j/6),d=j%2?1:-1,out=.05*(1-j/7);const [cx,cy]=[x+Math.sin(a+d*.8)*out,y-Math.cos(a+d*.8)*out];s.ribbon([[x,y],[cx,cy]],.0012,.0009,[110,108,66],[140,134,88]);
    for(let k=0;k<13;k++){const g=r.in(.7,1.1);petal(s,cx+r.in(-.012,.012),cy+r.in(-.016,.012),a+r.in(-.6,.6),r.in(.014,.022),.0026,dim(r.pick([[126,124,82],[138,122,84],[108,108,74]]),g),4);}}}},
 sedge(s){const r=s.r;blades(s,58,{spread:.21,low:.5,high:1.02,w:[.0052,.0092],dry:.12,fan:1.5,arch:1.5,late:2.2,dye:[SAGE,MOSS],broken:.07,belly:.15});
  for(let i=0;i<few(7);i++){const l=stem(s,.6,.9,.19,.5,.0026);for(let j=0;j<4;j++){const [x,y,a]=along(l,.72+.09*j),d=j%2?1:-1;for(let k=0;k<12;k++)petal(s,x+Math.sin(a+d*.35)*k*.0042,y-Math.cos(a+d*.35)*k*.0042,a+d*.35+(k%2?.6:-.6),.011,.0024,dim(r.pick([[92,72,48],[116,92,58],[74,60,44]]),r.in(.8,1.15)),4);}}},
 weeds(s){const r=s.r;blades(s,40,{spread:.25,low:.42,high:.97,w:[.0042,.0086],dry:.2,arch:1.2,late:1.6,broken:.06});
  // Dock and plantain low down, clover between, a rusty dock spike and small flowers above.
  for(let i=0;i<few(11);i++){const x=.5+r.in(-.26,.26),l=fit(k=>curve(x+r.in(-.02,.02)*k,1,(x-.5)*2.2*k+r.in(-.2,.2),r.in(.24,.46)*k,(x-.5)*2.4*k,12,2)),g=r.in(.66,1.04),c=green(r,OLIVE,MOSS);
   s.ribbon(l,r.in(.021,.034),0,dim(c[0],g),dim(c[1],g*.92),.4,0,t=>t<.25?.16:Math.sin(Math.PI*((t-.25)/.75)**.8)*.95+.03);s.ribbon(l,.0022,.0006,dim([126,130,80],g),dim([134,138,86],g));}
  for(let i=0;i<few(9);i++){const l=stem(s,.24,.5,.27,.5,.0018),[x,y]=l.at(-1),g=r.in(.75,1.05);for(let k=0;k<3;k++)petal(s,x,y,(k-1)*1.9+r.in(-.2,.2),.036,.0145,dim([84,104,50],g));}
  for(let i=0;i<few(2);i++){const l=stem(s,.7,.88,.14,.15,.0042);for(let j=0;j<95;j++){const [x,y,a]=along(l,r.in(.52,1));petal(s,x,y,a+r.pick([-1,1])*r.in(.4,1.3),r.in(.012,.024),.0042,dim(r.pick([[136,84,56],[116,68,46],[150,106,68]]),r.in(.75,1.1)),4);}}
  for(let i=0;i<few(7);i++){const l=stem(s,.4,.8,.24,.7,.0036),[x,y]=l.at(-1),big=r.in(.6,1.15);s.tip=r.in(.24,.58);
   for(let k=0;k<4;k++){const [u,v,a]=along(l,.25+.17*k);petal(s,u,v,a+(k%2?.8:-.8),r.in(.035,.06),.009,dim([86,104,54],r.in(.7,1.05)));}
   s.flat=y;if(i%3==0){for(let k=0;k<13;k++)petal(s,x,y,k*TAU/13,.022*big,.0042*big,dim([158,156,140],r.in(.8,1.03)),4);petal(s,x-.008,y,Math.PI/2,.016,.008,[158,126,44],5);}
   else for(let k=0;k<6;k++)petal(s,x,y,k*TAU/6+.2,.019*big,.008*big,dim([172,142,42],r.in(.8,1.03)),4);s.flat=null;s.tip=null;}},
 feather(s){const r=s.r;blades(s,72,{spread:.24,low:.46,high:.95,w:[.0034,.0064],dry:.78,arch:1.2,late:1.8,broken:.09});
  for(let i=0;i<few(13);i++){const l=stem(s,.76,.97,.19,.9,.0022);
   for(let j=0;j<54;j++){const t=.66+.335*j/54,[x,y,a]=along(l,t),d=j%2?1:-1,g=r.in(.78,1.1);
    s.ribbon(curve(x,y,a+d*r.in(.12,.5),r.in(.026,.05)*(1.2-(t-.66)*1.7),d*.35,4),.0016,.0004,dim([122,104,70],g),dim([156,138,100],g),.4,.6);}}},
 rush(s){const r=s.r;blades(s,54,{spread:.25,low:.42,high:.95,w:[.0048,.0092],dry:.15,arch:1.4,late:2.2,dye:[MOSS,SAGE],broken:.08});
  // Leafy bilberry shoots and soft moss cushions among the wood-rush.
  for(let i=0;i<few(10);i++){const l=stem(s,.36,.74,.27,.5,.003);for(let j=0;j<20;j++){const [x,y,a]=along(l,.2+.8*j/20),g=r.in(.62,1.02);petal(s,x,y,a+(j%2?1:-1)*r.in(.5,1.1),r.in(.032,.05),r.in(.0095,.014),dim(r.pick([[82,98,50],[72,92,48],[98,106,54],[126,86,54]]),g));}}
  for(let i=0;i<few(420);i++){const x=.5+r.in(-.33,.33),h=.13*Math.cos((x-.5)*4)*(.6+.4*Math.sin(x*31)),y=1-r()*h;s.ribbon(curve(x,y,r.in(-.7,.7),.026,r.in(-.4,.4),4),.0022,.0006,[56,66,24],dim([104,114,48],r.in(.7,1.1)));}
  for(let i=0;i<few(5);i++){const l=stem(s,.6,.88,.2,.4,.002),[x,y]=l.at(-1);for(let k=0;k<13;k++){const a=r.in(-1.3,1.3),q=curve(x,y,a,r.in(.02,.05),.3,3);s.ribbon(q,.001,.0008,[96,82,56],[112,90,60]);petal(s,q[2][0],q[2][1],a,.012,.0034,dim([122,90,58],r.in(.8,1.1)),4);}}},
 hay(s){const r=s.r;blades(s,82,{spread:.25,low:.42,high:1.02,w:[.0036,.0078],dry:.68,arch:1.3,late:1.5,broken:.42});
  for(let i=0;i<few(4);i++){const l=stem(s,.74,.95,.17,.5,.0026);for(let j=0;j<34;j++){const [x,y,a]=along(l,.72+.27*j/34);s.ribbon(curve(x,y,a+(j%2?1:-1)*r.in(.2,.7),r.in(.016,.03),0,3),.0021,.0004,dim([126,106,70],r.in(.75,1.1)),dim([170,148,104],r.in(.75,1.1)));}}},
 umbel(s){const r=s.r;blades(s,48,{spread:.25,low:.42,high:.97,w:[.004,.0084],dry:.17,arch:1.2,late:1.7,dye:[OLIVE,SAGE],broken:.06});
  // Feathered leaves of cow parsley, then its flat white heads, and one thistle.
  for(let i=0;i<few(9);i++){const l=stem(s,.3,.62,.26,.7,.0026);for(let j=0;j<11;j++){const t=.3+.7*j/11,[x,y,a]=along(l,t);for(const d of [-1,1]){const q=curve(x,y,a+d*.95,.085*(1.15-t),-d*.4,6);s.ribbon(q,.0014,.0006,[72,84,44],[96,112,58]);
    for(let k=1;k<6;k++)for(const e of [-1,1])petal(s,q[k][0],q[k][1],a+d*.75+e*.6,.02*(1.15-t)+.006,.0038,dim([88,108,54],r.in(.72,1.06)),4);}}}
  for(let i=0;i<few(3);i++){const l=stem(s,.66,.92,.2,.2,.0032),[x,y]=l.at(-1);s.flat=y;for(let k=0;k<13;k++){const a=(k/12-.5)*2.1,q=curve(x,y,a,.052+.01*Math.cos(a),-a*.3,5);s.ribbon(q,.0012,.0008,[104,112,66],[124,130,82]);const [u,v]=q[4];for(let e=0;e<8;e++)petal(s,u+r.in(-.012,.012),v+r.in(-.009,.007),r.in(0,TAU),.0075,.0032,dim([146,146,128],r.in(.66,1.05)),4);}s.flat=null;}
  {const l=stem(s,.76,.84,.1,.1,.005);for(let j=0;j<14;j++){const [x,y,a]=along(l,.16+.72*j/14),d=j%2?1:-1,q=curve(x,y,a+d*.9,.1*(1.1-j/20),d*.5,7);s.ribbon(q,.011,.0004,[74,88,56],[120,132,92],.5,.3);for(let k=1;k<6;k++)for(const e of [-1,1])s.ribbon(curve(q[k][0],q[k][1],a+d*.9+e*1.1,.022,0,3),.004,.0003,[84,100,64],[152,152,112]);}
   const [x,y,a]=along(l,1);s.flat=y;petal(s,x,y+.012,a,.046,.017,[84,96,62]);for(let k=0;k<44;k++)s.ribbon(curve(x,y-.024,a+r.in(-.75,.75),r.in(.024,.04),0,3),.0018,.0008,[92,60,88],dim([124,82,116],r.in(.8,1.08)));s.flat=null;}}
,
 cropbloom(s){blades(s,26,{spread:.24,low:.2,high:.62,w:[.0036,.0064],dry:.22,arch:1.1});for(let i=0;i<few(3);i++)rape(s,.74,.97,i%3==2?.45:.25);},
 cropyoung(s){blades(s,30,{spread:.24,low:.2,high:.6,w:[.0036,.0064],dry:.1,arch:1.1});for(let i=0;i<few(3);i++)rape(s,.6,.93,i%2?.1:.25);},
 croppod(s){blades(s,26,{spread:.24,low:.2,high:.62,w:[.0036,.0064],dry:.35,arch:1.1});for(let i=0;i<few(3);i++)rape(s,.72,.97,i%3==0?.5:1);},
 cropdry(s){blades(s,34,{spread:.24,low:.26,high:.8,w:[.0036,.0064],dry:.5,arch:1.2,broken:.15});for(let i=0;i<few(3);i++)rape(s,.62,.95,1,i%2);}
};
const bands=a=>Array.from({length:10},(_,b)=>{let n=0;for(let y=Math.floor(b*T/10);y<Math.floor((b+1)*T/10);y++)for(let x=0;x<T;x++)n+=a(x,y);return n/(T*T/10);}).reverse();
const show=l=>l.map(v=>v.toFixed(3)).join(' ');

const old=readPng(path.join(ROOT,'meadow.png')),oldn=readPng(path.join(ROOT,'meadow_n.png'));
const W=T*4,H=T*5,col=Buffer.alloc(W*H*4),nrm=Buffer.alloc(W*H*3);
for(let y=0;y<T*2;y++)for(let x=0;x<W;x++){for(let i=0;i<4;i++)col[(y*W+x)*4+i]=old.d[(y*W+x)*old.c+i];for(let i=0;i<3;i++)nrm[(y*W+x)*3+i]=oldn.d[(y*W+x)*oldn.c+i];}
// What the five cards of the older clump hide on average: tiles 0, 1, 3, 0 and 2.
const tile=i=>bands((x,y)=>old.d[(y*W+x+i*T)*old.c+3]>107?1:0);
const goal=Array(10).fill(0);for(const i of [0,1,3,0,2])tile(i).forEach((v,k)=>goal[k]+=v/5);
console.log('older clump, root to tip',show(goal));
// The crop hides through three cards what loose petals and leaves used to.
const grassland=[...goal],crop=(process.env.CROP??'.09 .11 .12 .12 .11 .10 .12 .14 .11 .03').split(' ').map(Number);
let index=0,bad=0;
for(const [name,draw] of Object.entries(DRAW)){
 (name.startsWith('crop')?crop:grassland).forEach((v,k)=>goal[k]=v);
 const trial=()=>{const s=new Sheet(index+41);draw(s);const out=s.done(),cover=bands((x,y)=>out.a[y*T+x]/(SS*SS)>.42?1:0);
  // Too thin counts three times as much as too thick, and the upper half double.
  return {out,cover,off:cover.reduce((n,v,k)=>n+(k>4?2:1)*(v<goal[k]?3*(goal[k]-v):v-goal[k]),0)};};
 SS=1;N=T;let best={off:1e9};
 for(rich of [.3,.45,.6,.8,1])for(thick=.3;thick<1.5;thick+=.08){const t=trial();if(t.off<best.off)best={off:t.off,thick,rich};}
 SS=3;N=T*SS;({thick,rich}=best);const {out,cover}=trial();
 const all=cover.reduce((a,b)=>a+b)/goal.reduce((a,b)=>a+b),ok=all>.95&&all<(name.startsWith("crop")?1.8:1.25);bad+=!ok;
 console.log(String(index+8).padStart(2),name.padEnd(8),`blades ${thick.toFixed(2)} heads ${rich} in all ${all.toFixed(2)}`,ok?'':'OFF',show(cover));
 const tx=index%4*T,ty=(2+(index>>2))*T;
 // Spread edge colours into the clear area so small mipmaps keep their colour.
 const levels=[{s:T,c:out.c,w:out.a}];
 while(levels.at(-1).s>1){const p=levels.at(-1),s=p.s/2,c=new Float32Array(s*s*3),w=new Float32Array(s*s);
  for(let y=0;y<p.s;y++)for(let x=0;x<p.s;x++){const q=(y>>1)*s+(x>>1),k=y*p.s+x;w[q]+=p.w[k];for(let i=0;i<3;i++)c[q*3+i]+=p.c[k*3+i];}levels.push({s,c,w});}
 for(let y=0;y<T;y++)for(let x=0;x<T;x++){const k=y*T+x,o=(ty+y)*W+tx+x,a=out.a[k]/(SS*SS);
  let l=0;while(!levels[l].w[(y>>l)*levels[l].s+(x>>l)])l++;const q=(y>>l)*levels[l].s+(x>>l);
  for(let i=0;i<3;i++)col[o*4+i]=Math.min(255,levels[l].c[q*3+i]/levels[l].w[q]);col[o*4+3]=a*255;
  const nx=a?out.n[k*2]/out.a[k]:127.5,ny=a?out.n[k*2+1]/out.a[k]:127.5,ux=nx/127.5-1,uy=ny/127.5-1;
  nrm[o*3]=127.5+(nx-127.5)*a;nrm[o*3+1]=127.5+(ny-127.5)*a;nrm[o*3+2]=127.5+127.5*Math.sqrt(Math.max(.05,1-ux*ux-uy*uy));}
 index++;
}
if(bad)process.exitCode=1;
const to=process.argv[2]??ROOT;
writePng(path.join(to,'meadow.png'),{w:W,h:H,c:4,d:col});writePng(path.join(to,'meadow_n.png'),{w:W,h:H,c:3,d:nrm});
if(process.argv[2]){// On a plain ground, a quarter of the size, to look at.
 const q=W/4,p=Buffer.alloc(q*T*9/4);for(let y=0;y<T*3/4;y++)for(let x=0;x<q;x++)for(let i=0;i<3;i++){let v=0;for(let b=0;b<4;b++)for(let a=0;a<4;a++){const k=((y*4+b+T*2)*W+x*4+a)*4;v+=col[k+i]*col[k+3]/255+60*(1-col[k+3]/255);}p[(y*q+x)*3+i]=v/16;}
 writePng(path.join(to,'preview.png'),{w:q,h:T*3/4,c:3,d:p});}
