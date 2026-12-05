import {copyFileSync,mkdirSync,readFileSync,writeFileSync} from 'node:fs';

const root=new URL('../android/app/src/main/',import.meta.url);
const asset=new URL('../assets/icon-only.png',import.meta.url);
const manifest=new URL('AndroidManifest.xml',root);
const raw=new URL('res/drawable-nodpi/',root);
const base=new URL('res/drawable/',root);
const adaptive=new URL('res/drawable-anydpi-v26/',root);

for(const dir of [raw,base,adaptive])mkdirSync(dir,{recursive:true});
copyFileSync(asset,new URL('aphelion_icon.png',raw));
writeFileSync(new URL('aphelion_launcher.xml',base),
  '<bitmap xmlns:android="http://schemas.android.com/apk/res/android" android:src="@drawable/aphelion_icon" android:gravity="fill" />\n');
writeFileSync(new URL('aphelion_launcher.xml',adaptive),
  '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n' +
  '    <background android:drawable="@android:color/black" />\n' +
  '    <foreground android:drawable="@drawable/aphelion_icon" />\n' +
  '</adaptive-icon>\n');

let xml=readFileSync(manifest,'utf8');
for(const attr of ['icon','roundIcon']){
  const current='android:'+attr+'="@drawable/aphelion_launcher"';
  const old='android:'+attr+'="@mipmap/ic_launcher'+(attr==='roundIcon'?'_round':'')+'"';
  if(!xml.includes(current)&&!xml.includes(old))throw new Error('Unexpected Android launcher icon in '+attr);
  xml=xml.replace(old,current);
}
writeFileSync(manifest,xml);
