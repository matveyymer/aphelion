import fs from 'node:fs';import {MeshoptDecoder} from 'meshoptimizer';
await MeshoptDecoder.ready;
const source=fs.readFileSync('tevy.glb'); const jlen=source.readUInt32LE(12),g=JSON.parse(source.slice(20,20+jlen));const b=source.slice(28+jlen);let bins=[b];let offset=b.length;
for(const v of g.bufferViews){let e=v.extensions?.EXT_meshopt_compression;if(!e)continue; const dst=Buffer.alloc(e.count*e.byteStride);MeshoptDecoder.decodeGltfBuffer(dst,e.count,e.byteStride,b.subarray(e.byteOffset??0,(e.byteOffset??0)+e.byteLength),e.mode,e.filter??'NONE');v.buffer=0;v.byteOffset=offset;v.byteLength=dst.length;delete v.extensions.EXT_meshopt_compression;if(Object.keys(v.extensions).length===0)delete v.extensions;bins.push(dst);offset+=dst.length;}
g.buffers=[{byteLength:offset,uri:'tevy-decoded.bin'}];g.extensionsUsed=g.extensionsUsed.filter(x=>x!=='EXT_meshopt_compression');g.extensionsRequired=(g.extensionsRequired??[]).filter(x=>x!=='EXT_meshopt_compression');fs.writeFileSync('tevy-decoded.bin',Buffer.concat(bins));
for(const [index,img] of g.images.entries()){let v=g.bufferViews[img.bufferView];fs.writeFileSync('tex'+index+'.ktx2',b.subarray(v.byteOffset,v.byteOffset+v.byteLength));delete img.bufferView;delete img.mimeType;img.uri='tex'+index+'.png';}
for(const t of g.textures){t.source=t.extensions.KHR_texture_basisu.source;delete t.extensions;}
g.extensionsUsed=g.extensionsUsed.filter(x=>x!=='KHR_texture_basisu');g.extensionsRequired=g.extensionsRequired.filter(x=>x!=='KHR_texture_basisu');fs.writeFileSync('tevy-decoded.gltf',JSON.stringify(g));
