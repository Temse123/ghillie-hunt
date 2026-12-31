// Offline connected twig clusters from the separate elm leaves.
const fs=require('fs'),P=require('pngjs').PNG
// Optional offline generation. Requires pngjs. Run from project root.
const src=fs.readdirSync('assets/pbr').filter(s=>s.startsWith('LeafSet005_2K-PNG_'))
const read=n=>P.sync.read(fs.readFileSync('assets/pbr/'+src.find(f=>f.endsWith('_'+n+'.png'))))
const color=read("Color"), opacity=read("Opacity"), normal=read("NormalGL")
let seed=67711,rand=()=> (seed=Math.imul(seed,1664525)+1013904223>>>0)/4294967296
let diffuse=new P({width:2048,height:1024}),norm=new P({width:2048,height:1024})
for(let k=0;k<norm.data.length;k+=4)norm.data.writeUInt32LE(0xffff8080,k)
let offset=0
function put(x,y,r,g,b,nx=128,ny=128,nz=255){
 if(x<=2||x>=1021||y<=2||y>=1021)return
 let i=4*((y|0)*2048+offset+(x|0))
 let d=diffuse.data; d[i]=r;d[i+1]=g;d[i+2]=b;d[i+3]=255
 d=norm.data;d[i]=nx;d[i+1]=ny;d[i+2]=nz
}
function twig(x,y,u,v,w){
 let l=Math.hypot(x-u,y-v)
 for(let a=0;a<l;a+=.63){
  let t=a/l,h=w*(1-t*.51)
  for(let dx=-h;dx<h;dx++)for(let dy=-h;dy<h;dy++)if(dx*dx+dy*dy<h*h)put(x+(u-x)*t+dx,y+(v-y)*t+dy,84+12*dx/h,75+15*dx/h,45)
 }
}
function leaf(x,y,a,l,light){
 let [x0,y0,w,h]=rand()>.5?[.451,.097,.218,.707]:[.752,.065,.231,.785]
 let c=Math.cos(a),s=Math.sin(a),width=.57*l
 for(let dx=-l;dx<=l;dx++)for(let dy=-l;dy<=l;dy++){
  let u=(c*dx+s*dy)/width+.5,v=(c*dy-s*dx)/l+1
  if(u<0||u>=1||v<0||v>=1)continue
  let i=4*(Math.floor((u*w+x0)*color.width)+Math.floor((y0+v*h)*color.height)*color.width)
  if(opacity.data[i]<125)continue
  let nx=normal.data[i]-128,ny=normal.data[i+1]-128,bright=light*(.99-.36*v)
  put(x+dx,y+dy,color.data[i]*bright*1.23,color.data[i+1]*bright*1.03,color.data[i+2]*bright*.87,128+(nx*c+ny*s)*.76,128+(ny*c-nx*s)*.76,normal.data[i+2])
 }
}
function shoot(x,y,angle,len,depth,scale) {
 let n=depth?6:4
 for(let i=0;i<n;i++){
  let a=angle+(rand()-.5)*.26
  let u=x+Math.sin(a)*len/n,v=y-Math.cos(a)*len/n
  twig(x,y,u,v,(depth*2+.86)*(1.15-i/n*.66))
  for(let side of [-1,1]){
   let b=a+side*(.5+rand()*.68)
   if(depth && (depth<2||i>0 && (i<5 || side==1))) shoot(u,v,b,len*(.28+.21*rand())*(1.16-i/n*.67),depth-1,scale)
   else if(!depth)leaf(u,v,b,(67+rand()*45)*scale,.85+.54*rand())
  }
  x=u;y=v
 }
 leaf(x,y,angle,91*scale,1.1)
}
shoot(511,1015,0,727,2,.69)
offset=1024
shoot(500,1015,-.075,728,1,1.37)
for(let [p,n] of [[diffuse,'elm'],[norm,'elm_nor_gl']])fs.writeFileSync('assets/pbr/'+n+'.png',P.sync.write(p))
