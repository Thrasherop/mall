// Extracts matching files from a zip on the web without downloading all of it.
//   node tools/fetch-from-zip.mjs <url> <folder> <pattern>
// Godot's export templates are a 1.3 GB zip; the web one inside is 10 MB.
import zlib from 'zlib'; import fs from 'fs'; import path from 'path';
const [,, url, out, re] = process.argv;
const h = await fetch(url,{method:'HEAD'}); const size=+h.headers.get('content-length'); const real=h.url;
async function range(a,b){ for(let i=0;i<8;i++){ try{ const r=await fetch(url,{headers:{Range:`bytes=${a}-${b}`}}); if(r.status!==206) throw new Error('status '+r.status); return Buffer.from(await r.arrayBuffer()); }catch(e){ console.error('retry',e.message);} } throw new Error('range failed'); }
const tail=await range(size-70000,size-1); const e=tail.lastIndexOf(Buffer.from([0x50,0x4b,5,6]));
const cdSize=tail.readUInt32LE(e+12), cdOff=tail.readUInt32LE(e+16); const cd=await range(cdOff,cdOff+cdSize-1);
let p=0; while(p<cd.length && cd.readUInt32LE(p)===0x02014b50){
 const method=cd.readUInt16LE(p+10), cs=cd.readUInt32LE(p+20), us=cd.readUInt32LE(p+24), n=cd.readUInt16LE(p+28), x=cd.readUInt16LE(p+30), c=cd.readUInt16LE(p+32), off=cd.readUInt32LE(p+42); const name=cd.toString('utf8',p+46,p+46+n); p+=46+n+x+c;
 if(!re){console.log(us,name);continue;}
 if(!new RegExp(re).test(name)||name.endsWith('/')) continue;
 const lh=await range(off,off+29); const start=off+30+lh.readUInt16LE(26)+lh.readUInt16LE(28); const parts=[]; const step=4<<20;
 for(let a=start;a<start+cs;a+=step) parts.push(await range(a,Math.min(a+step,start+cs)-1));
 let d=Buffer.concat(parts); if(method===8) d=zlib.inflateRawSync(d); const f=path.join(out,path.basename(name)); fs.writeFileSync(f,d); console.log('wrote',f,d.length);
}
