// Optional re-download of original CC0 source maps. No runtime network usage.
import {mkdirSync,existsSync,writeFileSync} from 'node:fs'
const dir = new URL('../assets/pbr/',import.meta.url)
mkdirSync(dir,{recursive:true})
const materials={
 forrest_ground_01:'2k',forest_leaves_02:'2k',stony_dirt_path:'2k',pine_bark:'2k',
 mossy_rock:'1k',hessian_230:'1k',dark_wood:'1k',rusty_iron_02:'1k',
}
const list=[]
for (const [id,res] of Object.entries(materials)) {
 const types=['diff','nor_gl','arm']
 if(res=='2k' && id!='pine_bark')types.push('disp')
 for (const type of types) list.push([id,res,type])
}
async function run() {
 while (list.length) {
  const [id,res,type]=list.shift()
  const file=id+'_'+type+'_'+res+'.jpg'
  const target=new URL(file,dir)
  if(existsSync(target))continue
  const url='https://dl.polyhaven.org/file/ph-assets/Textures/jpg/'+res+'/'+id+'/'+file.replace('forest_leaves_02_diff_', 'forest_leaves_02_diffuse_')
  try {
   const response=await fetch(url,{signal:AbortSignal.timeout(60000)})
   if(!response.ok)throw new Error(response.status)
   const data=Buffer.from(await response.arrayBuffer())
   if(data.readUInt16BE(0)!==0xffd8)throw new Error('Invalid JPEG')
   writeFileSync(target,data)
   console.log(file,data.length)
  }catch(e){console.error('FAILED',file,String(e),e.cause?.code)}
 }
}
await Promise.all([run(),run(),run()])
