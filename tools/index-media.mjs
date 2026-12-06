// Rebuild the integrity index carried by the OTA HTML after replacing local media.
import { createHash } from 'node:crypto';
import { readFileSync, readdirSync, writeFileSync } from 'node:fs';
const root = new URL('../www/', import.meta.url);
const paths = ['tex', 'models', 'vendor'].flatMap(dir =>
  readdirSync(new URL(dir, root), { recursive: true })
    .filter(name => /\.(?:jpg|png|glb)$/.test(name) || name === 'model-viewer.min.js')
    .map(name => dir + '/' + name.replaceAll('\\', '/'))
).sort();
const index = Object.fromEntries(paths.map(path => [
  path, createHash('sha256').update(readFileSync(new URL(path, root))).digest('hex')
]));
const html = new URL('index.html', root);
const source = readFileSync(html, 'utf8');
const pattern = /const MEDIA_INDEX=\{[^}]*\};/;
if (!pattern.test(source)) throw Error('Missing media index');
writeFileSync(html, source.replace(pattern, 'const MEDIA_INDEX=' + JSON.stringify(index, null, 2) + ';'));
