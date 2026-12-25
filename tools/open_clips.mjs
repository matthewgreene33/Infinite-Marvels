// Unpacks the squeezed Mesh2Motion clips into plain glTF that bake_moves.py can read.
// npm i @gltf-transform/core @gltf-transform/extensions meshoptimizer; node open_clips.mjs <folder of .glb> <folder for .gltf>
import { NodeIO } from '@gltf-transform/core';
import { ALL_EXTENSIONS } from '@gltf-transform/extensions';
import { MeshoptDecoder } from 'meshoptimizer';
import fs from 'fs';
await MeshoptDecoder.ready;
const io = new NodeIO().registerExtensions(ALL_EXTENSIONS).registerDependencies({ 'meshopt.decoder': MeshoptDecoder });
const [from, to] = process.argv.slice(2);
for (const f of fs.readdirSync(from).filter(f => f.endsWith('.glb'))) {
  const doc = await io.read(from + '/' + f);
  doc.getRoot().listExtensionsUsed().forEach(e => e.dispose());
  doc.getRoot().listMeshes().forEach(m => m.dispose());
  await io.write(to + '/' + f.replace('.glb', '.gltf'), doc);
}
