// Собирает www/music/playlist.json из аудиофайлов в папке www/music
import fs from 'node:fs';
const d = new URL('../www/music/', import.meta.url);
const list = fs.readdirSync(d).filter(f => /\.(mp3|m4a|aac|ogg|wav|flac)$/i.test(f)).sort((a, b) => a.localeCompare(b, 'ru'));
fs.writeFileSync(new URL('playlist.json', d), JSON.stringify(list, null, 1));
console.log('playlist.json:', list.length, 'файлов');
