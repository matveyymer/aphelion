// Собирает www/index.html из src/ (порядок — в src/manifest.json). Запуск: node tools/build.mjs [--check]
import { readFileSync, writeFileSync } from 'node:fs';
const root = new URL('../', import.meta.url);
const manifest = JSON.parse(readFileSync(new URL('src/manifest.json', root), 'utf8'));
const out = manifest.map(p => (p.pre || '') + readFileSync(new URL('src/' + p.file, root), 'utf8').replace(/\r\n/g, '\n') + (p.post || '')).join('');
const target = new URL('www/index.html', root);
if (process.argv.includes('--check')) {
  const cur = readFileSync(target, 'utf8').replace(/\r\n/g, '\n');
  if (cur !== out) { console.error('www/index.html не совпадает со src/: запусти node tools/build.mjs'); process.exit(1); }
  console.log('index.html совпадает со src/');
} else { writeFileSync(target, out); console.log('собрано www/index.html,', out.length, 'символов'); }
