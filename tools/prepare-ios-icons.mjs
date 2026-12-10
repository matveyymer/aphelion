import {readFileSync,writeFileSync,mkdirSync,copyFileSync,existsSync} from 'node:fs';
import {fileURLToPath} from 'node:url';
import {join,resolve} from 'node:path';

const repo=fileURLToPath(new URL('../',import.meta.url));
const app=resolve(process.argv[2]||join(repo,'ios/App/App'));
const delegate=join(app,'AppDelegate.swift');
const storyboard=join(app,'Base.lproj/Main.storyboard');
const iconNames=['AphelionLight','AphelionSaturn'];
let swift=readFileSync(delegate,'utf8'),xml=readFileSync(storyboard,'utf8');
if(!/^import Capacitor\b/m.test(swift)||!/^import UIKit\b/m.test(swift))throw Error('Unexpected Capacitor AppDelegate imports');
if(!swift.includes('// APHELION_ALTERNATE_ICONS'))swift+='\n'+readFileSync(join(repo,'tools/aphelion-ios-icons.swift'),'utf8');
if(!xml.includes('customClass="AphelionBridgeViewController"')){
  const match=/<viewController\b[^>]*\bcustomClass="CAPBridgeViewController"[^>]*>/g;
  if((xml.match(match)||[]).length!==1)throw Error('Main.storyboard must contain exactly one Capacitor bridge scene');
  xml=xml.replace(match,tag=>tag.replace('customClass="CAPBridgeViewController"','customClass="AphelionBridgeViewController"')
    .replace(/\s+customModuleProvider="[^"]*"/,'').replace('customModule="Capacitor"','customModule="App" customModuleProvider="target"'));
}
if(!xml.includes('customClass="AphelionBridgeViewController" customModule="App" customModuleProvider="target"'))throw Error('Incorrect Aphelion storyboard class');
const source=join(repo,'assets/ios-icons');
for(const name of iconNames){
  const image=join(source,name+'.png'),bytes=readFileSync(image);
  if(bytes.length<1000||bytes.readUInt32BE(0)!==0x89504e47||bytes.readUInt32BE(16)!==1024||bytes.readUInt32BE(20)!==1024||bytes[25]!==2)
    throw Error(name+' must be a 1024×1024 opaque RGB PNG');
  const dir=join(app,'Assets.xcassets',name+'.appiconset');
  mkdirSync(dir,{recursive:true});copyFileSync(image,join(dir,name+'.png'));
  const manifest={images:[{filename:name+'.png',idiom:'universal',platform:'ios',size:'1024x1024'}],info:{author:'xcode',version:1}};
  writeFileSync(join(dir,'Contents.json'),JSON.stringify(manifest,null,2)+'\n');
  if(!existsSync(join(dir,name+'.png')))throw Error('Missing '+name+' icon asset');
}
writeFileSync(delegate,swift);writeFileSync(storyboard,xml);
console.log('iOS alternate app icons configured: '+iconNames.join(', '));
