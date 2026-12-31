// Makes the snow footsteps, crawling and landing sounds from noise.
// Usage: node tools/snow_audio.mjs assets/audio/move
// Each one is set to the loudness of the summer sound it stands in for, so nobody
// is easier or harder to hear in the snow.
import fs from 'fs'
const out=process.argv[2],R=48000
let s=4711;const rnd=()=>{s=(s*1664525+1013904223)>>>0;return s/4294967296}
const noise=()=>(rnd()+rnd()+rnd()-1.5)*1.2
function read(f){const b=fs.readFileSync(f);let i=12;while(b.toString('latin1',i,i+4)!=='data')i+=8+b.readUInt32LE(i+4);const n=b.readUInt32LE(i+4)>>1,y=new Float64Array(n);for(let k=0;k<n;k++)y[k]=b.readInt16LE(i+8+k*2)/32768;return y}
const energy=y=>Math.sqrt(y.reduce((a,v)=>a+v*v,0))
function band(y,lo,hi){let l=0,h=0;const a=1-Math.exp(-2*Math.PI*hi/R),b=1-Math.exp(-2*Math.PI*lo/R);return y.map(v=>{l+=a*(v-l);h+=b*(l-h);return l-h})}
// Snow gives way in many tiny breaks, over a dull thud as it packs together.
function crunch(d,peaks,lo,hi,grains){
 const n=Math.floor(d*R),y=new Float64Array(n)
 for(let g=0;g<grains;g++){
  const [at,wide]=peaks[Math.floor(rnd()*peaks.length)],t=at+(rnd()+rnd()-1)*wide,i0=Math.floor(t*R);if(i0<0)continue
  const len=(.0015+.006*rnd()*rnd())*R,amp=.25+rnd()*rnd()*1.1
  for(let i=0;i<len*4&&i0+i<n;i++)y[i0+i]+=noise()*amp*Math.exp(-i/len)
 }
 const top=band(y,lo,hi),low=band(y,70,340)
 return top.map((v,i)=>v+low[i]*1.5)
}
function save(name,y,like){
 const ref=read(`${out}/${like}.wav`);let k=energy(ref)/energy(y);const top=y.reduce((a,v)=>Math.max(a,Math.abs(v)),0)
 // Round off rare peaks and keep the energy.
 for(let r=0;r<6;r++){const z=y.map(v=>Math.tanh(v*k*1.05)*.92);k*=energy(ref)/energy(z)}
 y=y.map(v=>Math.tanh(v*k*1.05)*.92)
 const f=Math.floor(.02*R);for(let i=0;i<f;i++)y[y.length-1-i]*=i/f
 const b=Buffer.alloc(44+y.length*2);b.write('RIFF',0);b.writeUInt32LE(36+y.length*2,4);b.write('WAVEfmt ',8);b.writeUInt32LE(16,16);b.writeUInt16LE(1,20);b.writeUInt16LE(1,22);b.writeUInt32LE(R,24);b.writeUInt32LE(R*2,28);b.writeUInt16LE(2,32);b.writeUInt16LE(16,34);b.write('data',36);b.writeUInt32LE(y.length*2,40)
 y.forEach((v,i)=>b.writeInt16LE(Math.round(Math.max(-1,Math.min(1,v))*32767),44+i*2))
 fs.writeFileSync(`${out}/${name}.wav`,b);console.log(name,'energy',energy(y).toFixed(2),'like',energy(ref).toFixed(2),'peak',Math.max(...y.map(Math.abs)).toFixed(2))
}
for(let i=0;i<5;i++)save('snow'+i,crunch(.34,[[.05,.035],[.05,.035],[.16+.02*rnd(),.05]],700,5200,240),'leaf'+i)
for(let i=0;i<5;i++)save('snowcrawl'+i,crunch(.62,[[.16,.13],[.34,.16],[.46,.1]],500,3400,330),'crawl'+i)
for(let i=0;i<3;i++)save('snowland'+i,crunch(.5,[[.03,.022],[.03,.022],[.12,.07]],350,4200,420),'land'+i)
