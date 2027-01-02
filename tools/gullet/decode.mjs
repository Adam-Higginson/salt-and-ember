// npm install --prefix reports/decoder --ignore-scripts meshoptimizer@1.3.0
// node tools/gullet/decode.mjs body_angle body_frontrear plate pillar
// Repack Studio's meshopt GLBs for the Blender 4.4 importer. Both stay private.
import {MeshoptDecoder as decoder} from "../../reports/decoder/node_modules/meshoptimizer/index.js";
import fs from "node:fs";
fs.closeSync(fs.openSync("reports/decoder/.gdignore", "a"));
await decoder.ready;
const dir="assets/third_party/tripo/gullet/source/";
for (const name of process.argv.slice(2)) {
 if (!/^[a-z_0-9]+$/.test(name)) throw new Error("Expected the name of a source model");
 const into=dir+name+".glb";
 const buf=fs.readFileSync(dir+name+"_raw.glb");
 const len=buf.readUInt32LE(12);
 const doc=JSON.parse(buf.subarray(20,20+len));
 const bin=buf.subarray(28+len);
 let offset=0,parts=[];
 for(const view of doc.bufferViews) {
  const ext=view.extensions?.EXT_meshopt_compression;
  let data;
  if(ext) {
   data=Buffer.alloc(view.byteLength);
   decoder.decodeGltfBuffer(data,ext.count,ext.byteStride,bin.subarray(ext.byteOffset,ext.byteOffset+ext.byteLength),ext.mode,ext.filter);
   delete view.extensions;
  } else {
   const start=view.byteOffset||0;
   data=bin.subarray(start,start+view.byteLength);
  }
  view.buffer=0;
  view.byteOffset=offset;
  const pad=Buffer.alloc((-data.length)&3);
  parts.push(data,pad);
  offset+=data.length+pad.length;
 }
 doc.buffers=[{byteLength:offset}];
 for (const key of ["extensionsUsed","extensionsRequired"]) {
  doc[key]=(doc[key]||[]).filter(e=>e!=="EXT_meshopt_compression");
  if(!doc[key].length)delete doc[key];
 }
 const json=Buffer.from(JSON.stringify(doc));
 const text=Buffer.concat([json,Buffer.alloc((-json.length)&3,32)]);
 fs.writeFileSync(into,Buffer.concat([Buffer.from(new Uint32Array([0x46546c67,2,28+text.length+offset,text.length,0x4e4f534a]).buffer),text,Buffer.from(new Uint32Array([offset,0x004e4942]).buffer),...parts]));
 console.log("Decoded",name);
}
