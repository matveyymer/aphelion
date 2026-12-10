// The OTA HTML carries the asset index, so older installations can restore the same files.
const MEDIA_INDEX={
  "tex/ariel.jpg": "74fcdd89d991724cdfa3d128083e0193dbba5fe6512d9750a980532b8085a468",
  "tex/callisto.jpg": "e9205cae023b0d4c97bc1cbd0f01b0b855bf07b37c1d9a5d8693a5557478a750",
  "tex/ceres.jpg": "d173a41a445206d97eaf03b6312fe9d2aa9f6a303c0660d3e3f4a652f0927c9c",
  "tex/charon.jpg": "be3142907b96db9853f32a8173daa9b1ced2e7a3c4599996a018fd10197452af",
  "tex/clouds.jpg": "f3c5a92ec610f118c21d34e69ac8eaff3fe476505b65ceb93591b21fd638a3b7",
  "tex/dione.jpg": "c22ac366b7dbec35588478321dc03f93fbb6452eae9e96f5e4a888f0518c5828",
  "tex/earth.jpg": "a138b5be651de50a4cf67dc2737dc1a802371631f531a7c237cd8bbfb6262e36",
  "tex/earthnight.jpg": "47a74cdb26391bd40d526b2b32f2111ce7d73283e1f5f8c6c658a7caf34038e2",
  "tex/enceladus.jpg": "7941a6e7189bff3829ac62af523effca3ffa9c30e51693f9a72424b3afa40c41",
  "tex/eris.jpg": "afa5fb82130a7bd7bd58ebc480da3589ab6a9ce166ed87325106e3c744e441c8",
  "tex/europa.jpg": "b32b09d6ae286fb7cf53cedd37021e4a60674af1e2c6e647ea34b4bd320b5b71",
  "tex/ganymede.jpg": "4940e4412f3acbd9842cd6783e0d6cf653c1137f6e5281a5928eefd5762d6316",
  "tex/haumea.jpg": "65b726b52b5f4a8ac2cf7d8e4390fc9fa607390925be9997d394727569ab948e",
  "tex/hi/earth-16k.jpg": "9c496b695a9e506bc68b74290bb706cf8e9df15f1ca94c9f28430209bdfb47fc",
  "tex/hi/earth.jpg": "88ab060b6e7d241cfc590c69f528fab2b3247b738d40124cb590999a6fe44abc",
  "tex/hi/jupiter.jpg": "0bd844bf20822c4e3e80882b077859833c0dac44c7e4e1e0cd63d1b1b6d43085",
  "tex/hi/mars.jpg": "4cc52149924abc6ae507d63032f994e1d42a55cb82c09e002d1a567ff66c23ee",
  "tex/hi/mercury.jpg": "5c8bd885ae3571c6ba2cd34b3446b9c6d767e314bf0ee8c1d5c147cadd388fc3",
  "tex/hi/moon.jpg": "d1875bcec83588ca25e4802e576f6bb9f88b39e1e403cb41ff55867419c54796",
  "tex/hi/saturn.jpg": "0d39a4a490c87c3edabe00a3881a29bb3418364178c79c534fe0986e97e09853",
  "tex/hi/sun.jpg": "f22b1cfb306ddce72a7e3b628668a0175b745038ce6268557cb2f7f1bdf98b9d",
  "tex/hi/venus.jpg": "9bc21a50577ed8ac734cda91058724c7a741c19427aa276224ce349351432c5b",
  "tex/iapetus.jpg": "aba26fb7d22a30dc238725a443f22cb16a18544139f1bc7f2d7b9de2a7f6f7ef",
  "tex/io.jpg": "33b63716f22b2f885f1041f6e356dfa354f6e0b7cc8cd688c3ce5ae1e8f157fc",
  "tex/jupiter.jpg": "f1364d9d4f402f4a50954c80fdfca9d2fda781c8ea1289197625e38600d8c0ae",
  "tex/makemake.jpg": "1f3cb5a9f70b142f87612302dccdce930a16e6637c97f0fcac4342f438366275",
  "tex/mars.jpg": "c1b221eb3908c65074767de0dd2ac4de31d7509e18629d464d4a2cb2d029f6a6",
  "tex/mercury.jpg": "7c8a3f983ade20dfe778e7379c6b6836257b795ae0debaaea683f0db986a9fd7",
  "tex/miranda.jpg": "288a6761881ee49b6d8c0322d8546479f55e8592b4b0be3d89515c045c8bcde6",
  "tex/moon.jpg": "d71576bda8a5b59031b01f2de3aedfd5897e1957b5fa2b5182508738a53cd17a",
  "tex/neptune.jpg": "6c4886f3dea0a85181c5d501be1bcb5c08eaec9cf0ad1871fed0268681cd69ec",
  "tex/oberon.jpg": "17a8627341a2bdf1aae5353845b5c6ed7cddbf0cdebd5bf354370b748b83f990",
  "tex/pluto.jpg": "d8fb92492256bc229eb3685c7e597f29f4e6266646f7163ec3b5597e1668f0cc",
  "tex/proximab.jpg": "2d4823e82d5ce5187279371e80c4d20d13298e2c3fbdf5b4e77e19b20dbd9684",
  "tex/rhea.jpg": "5203dc24f96826fae12b13a33e4e08f07f370d368149de8b72926e2e189bd3b7",
  "tex/saturn.jpg": "a482bbeec7258ac6b40e6bb0d33c274c0020270a883d053473d3c8f1df37c596",
  "tex/stars.jpg": "489748a28137bf524ea93bbcfeaa3f34328ba4250c17e225c7b0144c0abf9d01",
  "tex/sun.jpg": "b7789506225fa352ffa3c706097b107730e2fb01b3f5b0e05783516054653aaf",
  "tex/t1b.jpg": "333f07cd18e5eb5116f69bd9cfc1ba9f1a0d78169c6331287c784c6d7c243b58",
  "tex/t1c.jpg": "d85607a7cdb62e002241e82af96d0cbb63fcbd0f21df02912550db1ab0a68f1a",
  "tex/t1d.jpg": "c7aab30dc7a305d58aab30470016dcd6b7814d1e2307bb82e099181b3014d305",
  "tex/t1e.jpg": "5d8439d52a2d540315fd7c0dcf58a691438b9e4b758c8e74cabd4a9a7d1abc12",
  "tex/t1f.jpg": "3cd4d567a65393490bc4983a4ef9fc106980298c434f5b8ff3fa279aaeb746ac",
  "tex/t1g.jpg": "e2a8fcdef42faae9398bc5474c42b7d09a1f88ad61eaaa0a7f2f9807146adfc9",
  "tex/t1h.jpg": "68f4207fb6639f03f6562e040197e739eabfff67a127abcc308745e7e74860ec",
  "tex/tethys.jpg": "c955d07b6ffe3eaa2f29b75e9c6799b9ee8b936cf3901b90ea552c3b114101a5",
  "tex/titan.jpg": "65156eba431fe411b72650740e6dea35a038262a67b9d865a7348f419bbedb00",
  "tex/titania.jpg": "d9285285a34014650f37615083812e69ccaf59e7fb959ef77972504150f4d5f6",
  "tex/triton.jpg": "a49cbc7d145c4ee3bf90cd26b5c786cd674eaf337ce37d95492be6d240ec9897",
  "tex/umbriel.jpg": "cbf2b9f48dd48c137c90690c49fffbf5ba07caecbf0e8d574ef56887c5765c85",
  "tex/uranus.jpg": "ff6d6cc2ef5a1caa687e985b71f7817877c61c42babdb068b65bf133a6a2d87b",
  "tex/venus.jpg": "69418a28341ac49d3e335aa2daf553e49a1e8fd232da96d3d53d929bbbd45ad9"
};
// 3D-модели удалены только у «Вояджера-1»; остальные тела показываются текстурами
const MODEL_IDS=new Set();
const mediaText=(ru,en)=>document.documentElement.lang==='en'?en:ru;
let mediaDatabase;
function openMediaDatabase(){
  if(!mediaDatabase)mediaDatabase=new Promise((resolve,reject)=>{
    const req=indexedDB.open('aphelion-media',1);
    req.onupgradeneeded=()=>req.result.createObjectStore('files');
    req.onsuccess=()=>resolve(req.result);
    req.onerror=()=>reject(req.error);
  });
  return mediaDatabase;
}
async function savedMedia(key){
  const db=await openMediaDatabase();
  return new Promise((resolve,reject)=>{
    const req=db.transaction('files').objectStore('files').get(key);
    req.onsuccess=()=>resolve(req.result);req.onerror=()=>reject(req.error);
  });
}
async function saveMedia(key,blob){
  const db=await openMediaDatabase();
  return new Promise((resolve,reject)=>{
    const tx=db.transaction('files','readwrite');
    tx.oncomplete=resolve;tx.onabort=()=>reject(tx.error);
    tx.objectStore('files').put(blob,key);
  });
}
function mediaType(path){
  if(path.endsWith('.js'))return 'text/javascript';
  if(path.endsWith('.glb'))return 'model/gltf-binary';
  return path.endsWith('.png')?'image/png':'image/jpeg';
}
// SHA-256 на чистом JS: в iOS-приложении (capacitor://) crypto.subtle недоступен, и без запасного пути все файлы считались повреждёнными.
function sha256Js(buf){
  const K=new Uint32Array(64);{let n=2,c=0;while(c<64){let p=true;for(let d=2;d*d<=n;d++)if(n%d===0){p=false;break;}if(p){K[c++]=(Math.cbrt(n)%1)*4294967296>>>0;}n++;}}
  const H=new Uint32Array(8);{let n=2,c=0;while(c<8){let p=true;for(let d=2;d*d<=n;d++)if(n%d===0){p=false;break;}if(p){H[c++]=(Math.sqrt(n)%1)*4294967296>>>0;}n++;}}
  const src=new Uint8Array(buf),len=src.length,tot=((len+9+63)>>6)<<6,m=new Uint8Array(tot);
  m.set(src);m[len]=0x80;const dv=new DataView(m.buffer);dv.setUint32(tot-8,Math.floor(len/536870912));dv.setUint32(tot-4,(len<<3)>>>0);
  const w=new Uint32Array(64),h=new Uint32Array(H);
  const rr=(x,n)=>(x>>>n)|(x<<(32-n));
  for(let o=0;o<tot;o+=64){
    for(let i=0;i<16;i++)w[i]=dv.getUint32(o+i*4);
    for(let i=16;i<64;i++){const a=w[i-15],b=w[i-2];w[i]=(w[i-16]+(rr(a,7)^rr(a,18)^(a>>>3))+w[i-7]+(rr(b,17)^rr(b,19)^(b>>>10)))>>>0;}
    let [a,b,c,d,e,f,g,hh]=h;
    for(let i=0;i<64;i++){
      const t1=(hh+(rr(e,6)^rr(e,11)^rr(e,25))+((e&f)^(~e&g))+K[i]+w[i])>>>0;
      const t2=((rr(a,2)^rr(a,13)^rr(a,22))+((a&b)^(a&c)^(b&c)))>>>0;
      hh=g;g=f;f=e;e=(d+t1)>>>0;d=c;c=b;b=a;a=(t1+t2)>>>0;
    }
    h[0]+=a;h[1]+=b;h[2]+=c;h[3]+=d;h[4]+=e;h[5]+=f;h[6]+=g;h[7]+=hh;
  }
  return Array.from(h,v=>v.toString(16).padStart(8,'0')).join('');
}
async function mediaDigest(bytes){
  if(window.crypto&&crypto.subtle){
    try{
      const hash=await crypto.subtle.digest('SHA-256',bytes);
      return Array.from(new Uint8Array(hash),v=>v.toString(16).padStart(2,'0')).join('');
    }catch(_){}
  }
  return sha256Js(bytes);
}
async function localMedia(path){
  const hash=MEDIA_INDEX[path];
  const cached=await savedMedia(hash).catch(()=>null);
  if(cached)return cached;
  const response=await fetch(path);
  if(!response.ok)throw Error(path);
  const bytes=await response.arrayBuffer();
  if(await mediaDigest(bytes)!==hash)throw Error(path);
  return new Blob([bytes],{type:mediaType(path)});
}
async function remoteMedia(path){
  const url='https://raw.githubusercontent.com/matveyymer/aphelion/main/www/'+path;
  const cap=window.Capacitor,http=cap?.isNativePlatform?.()&&cap.Plugins?.CapacitorHttp;
  let bytes;
  if(http){
    const r=await http.get({url,responseType:'arraybuffer',connectTimeout:15000,readTimeout:90000});
    if(r.status!==200)throw Error('HTTP '+r.status);
    bytes=Uint8Array.from(atob(r.data),c=>c.charCodeAt(0));
  }else{
    const r=await fetch(url,{cache:'no-store'});
    if(!r.ok)throw Error('HTTP '+r.status);
    bytes=await r.arrayBuffer();
  }
  if(await mediaDigest(bytes)!==MEDIA_INDEX[path])throw Error(mediaText('Версия файла не совпала','File version mismatch')+' · '+path);
  const blob=new Blob([bytes],{type:mediaType(path)});
  await saveMedia(MEDIA_INDEX[path],blob);return blob;
}
async function updateMedia(){
  const button=document.getElementById('assetUpdate'),status=document.getElementById('assetStatus');
  if(button.disabled)return;
  button.disabled=true;
  const files=Object.keys(MEDIA_INDEX);
  let downloaded=false;
  const failed=[];
  try{
    for(const [i,path] of files.entries()){
      status.textContent=(i+1)+' / '+files.length+' · '+path.split('/').pop();
      try{await localMedia(path);}catch(_){
        try{await remoteMedia(path);downloaded=true;}
        catch(error){failed.push({path,message:error.message});}
      }
    }
    if(failed.length){
      status.textContent=mediaText('Не удалось восстановить файлов: ','Files that could not be restored: ')+failed.length+' · '+failed[0].path.split('/').pop()+' · '+failed[0].message;
      return;
    }
    status.textContent=mediaText('Файлы готовы к просмотру без сети.','Files are ready for offline viewing.');
    if(downloaded)status.textContent+=mediaText(' Перезапустите приложение, чтобы применить файлы.',' Restart the app to apply the files.');
  }catch(e){status.textContent=mediaText('Загрузка прервана. Можно повторить. ','Download interrupted. You can retry. ')+e.message;}
  finally{
    button.disabled=false;
    if(downloaded)document.getElementById('assetReload').hidden=false;
  }
}
async function mediaImage(path){
  const blob=await localMedia(path),url=URL.createObjectURL(blob);
  try{return await texImage(url);}finally{URL.revokeObjectURL(url);}
}
(function keepLocalModelRequestsInWebView(){
  // CapacitorHttp sends absolute URLs through its network bridge, including local blob URLs.
  if(typeof window.CapacitorWebFetch==='function'){
    const fetchWithBridge=window.fetch.bind(window);
    const browserFetch=window.CapacitorWebFetch.bind(window);
    window.fetch=(input,options)=>{
      const url=typeof input==='string'||input instanceof URL?String(input):input.url;
      return (/^(blob|data):/i.test(url)?browserFetch:fetchWithBridge)(input,options);
    };
  }
})();
let modelLibrary;
function loadModelViewer(){
  if(!modelLibrary)modelLibrary=(async()=>{
    try{
      const url=URL.createObjectURL(await localMedia('vendor/model-viewer.min.js'));
      try{await import(url);}finally{URL.revokeObjectURL(url);}
    }catch(first){
      // Запасной путь: подключаем встроенный файл напрямую, без blob-адреса.
      if(!customElements.get('model-viewer'))await import(new URL('vendor/model-viewer.min.js',document.baseURI).href);
    }
    if(!customElements.get('model-viewer'))throw Error('model-viewer');
    // Blob URLs are unique to each view, so released models cannot be reused.
    customElements.get('model-viewer').modelCacheSize=0;
  })().catch(error=>{modelLibrary=null;throw error;});
  return modelLibrary;
}
const mapModelStage=document.createElement('div');
mapModelStage.id='mapModel';mapModelStage.hidden=true;mapModelStage.inert=true;
mapModelStage.setAttribute('aria-hidden','true');
let mapModel=null;
function clearMapModel(){
  mapModelStage.hidden=true;
  mapModelStage.replaceChildren();
  if(mapModel?.url)URL.revokeObjectURL(mapModel.url);
  mapModel=null;
}
async function loadMapModel(entry){
  try{
    await loadModelViewer();
    if(mapModel!==entry)return;
    const blob=await localMedia('models/'+entry.body.id+'.glb');
    if(mapModel!==entry)return;
    entry.url=URL.createObjectURL(blob);
    const model=document.createElement('model-viewer');
    model.setAttribute('loading','eager');
    model.setAttribute('interaction-prompt','none');
    model.setAttribute('min-field-of-view','1deg');
    model.setAttribute('max-field-of-view','40deg');
    model.setAttribute('camera-orbit','35deg 70deg 100%');
    model.style.visibility='hidden';
    model.addEventListener('load',()=>{
      if(mapModel!==entry)return;
      entry.ready=true;
    },{once:true});
    model.addEventListener('error',()=>{
      if(mapModel!==entry)return;
      entry.ready=false;entry.failed=true;mapModelStage.hidden=true;
      mapModelStage.replaceChildren();
      URL.revokeObjectURL(entry.url);entry.url=null;
    },{once:true});
    entry.model=model;model.src=entry.url;mapModelStage.replaceChildren(model);
  }catch(_){
    if(mapModel===entry){entry.failed=true;mapModelStage.hidden=true;}
  }
}
const modelChip=document.createElement('div');modelChip.id='modelChip';modelChip.hidden=true;modelChip.setAttribute('role','status');
document.addEventListener('DOMContentLoaded',()=>document.body.appendChild(modelChip));if(document.body)document.body.appendChild(modelChip);
function updateMapModel(){
  const r=updateMapModel0();
  if(r){const t=mediaText('3D-модель NASA','NASA 3D model');if(modelChip.textContent!==t)modelChip.textContent=t;modelChip.hidden=false;}
  else if(!modelChip.hidden)modelChip.hidden=true;
  return r;
}
function updateMapModel0(){
  const body=follow;
  const voyager=body?.id==='voyager1';
  const radius=body?(voyager?7.3*cam.ppa/(KM_AU*1000):body.r*cam.ppa):0;
  const threshold=(voyager?13:48)*(mapModel?.body===body?0.75:1);
  if(dockMode!==null||!GFX.models||!body||!MODEL_IDS.has(body.id)||radius<threshold){
    if(mapModel)clearMapModel();
    return null;
  }
  if(mapModel?.body!==body){
    clearMapModel();
    mapModel={body,ready:false,failed:false};
    mapModelStage.hidden=false;
    loadMapModel(mapModel);
  }
  const entry=mapModel;
  if(entry.failed)return null;
  // Saturn's embedded geometry includes the rings; its bounding box spans the ring system.
  const diameter=2*radius*(body.id==='saturn'?2.3:1);
  const span=Math.min(768,Math.max(104,Math.round(diameter*1.12/4)*4));
  if(span!==entry.span){entry.span=span;mapModelStage.style.width=mapModelStage.style.height=span+'px';}
  const x=toX(body.pos[0]),y=toY(body.pos[1]);
  const axis=voyager?null:axisView(body,body.gp);
  const tilt=axis&&Math.hypot(axis[0],axis[1])>.025?Math.atan2(axis[0],axis[1]):0;
  const transform='translate('+snap(x-span/2)+'px,'+snap(y-span/2)+'px) rotate('+tilt.toFixed(3)+'rad)';
  if(entry.transform!==transform){entry.transform=transform;mapModelStage.style.transform=transform;}
  if(!entry.ready)return null;
  const fov=2*Math.atan(Math.tan(Math.PI/12)*span/(diameter*1.12));
  const fovSetting=Math.min(40,Math.max(1,fov*180/Math.PI)).toFixed(2)+'deg';
  if(entry.model.fieldOfView!==fovSetting)entry.model.fieldOfView=fovSetting;
  if(axis){
    const theta=(spinOf(body)*180/Math.PI).toFixed(2);
    const phi=(Math.acos(clamp(axis[2],-1,1))*180/Math.PI).toFixed(2);
    const orbit=theta+'deg '+phi+'deg 100%';
    if(entry.model.cameraOrbit!==orbit)entry.model.cameraOrbit=orbit;
  }
  if(entry.model.style.visibility!=='visible'){
    entry.model.jumpCameraToGoal();
    entry.model.style.visibility='visible';
  }
  return body;
}
let modelSession=0,modelURL,modelFocus;
function leaveNasaModel(){
  modelSession++;
  $('nasaContent').replaceChildren();
  $('nasaZoom').hidden=true;
  if(modelURL){URL.revokeObjectURL(modelURL);modelURL=null;}
}
async function showNasaModel(body){
  if(!GFX.models||dockMode==='model')return;
  modelFocus=document.activeElement;
  const stage=$('nasaContent'),status=$('nasaStatus'),session=++modelSession;
  $('nasaTitle').textContent=TR(body.name);
  $('nasaCredit').textContent=body.exo||['haumea','eris','makemake'].includes(body.id)?
    mediaText('NASA · художественная модель','NASA · artist’s concept'):body.id==='67p'?'Rosetta / OSIRIS · NASA PDS / ESA':mediaText('3D-модель NASA','NASA 3D model');
  status.textContent=mediaText('Загрузка модели…','Loading model…');
  showDock('model');$('nasaBack').focus();
  try{
    await loadModelViewer();
    const blob=await localMedia('models/'+body.id+'.glb');
    if(session!==modelSession)return;
    const model=document.createElement('model-viewer');
    modelURL=URL.createObjectURL(blob);
    model.alt=TR(body.name);
    model.setAttribute('camera-controls','');
    model.setAttribute('disable-pan','');
    model.setAttribute('touch-action','none');
    model.setAttribute('interaction-prompt','none');
    model.setAttribute('camera-orbit','35deg 70deg 85%');
    model.setAttribute('field-of-view','30deg');
    model.setAttribute('min-field-of-view','12deg');
    model.addEventListener('load',()=>{
      if(session!==modelSession)return;
      status.textContent='';$('nasaZoom').hidden=false;
    });
    model.addEventListener('error',async ev=>{
      if(session!==modelSession)return;
      status.textContent=mediaText('Не удалось отобразить 3D-модель.','Could not render the 3D model.')+' · '+String((ev&&ev.detail&&(ev.detail.sourceError&&ev.detail.sourceError.message||ev.detail.type))||'').slice(0,80);
      $('nasaZoom').hidden=true;
      if(body.id!=='voyager1')return;
      try{
        const image=await localMedia('models/voyager1.png');
        if(session!==modelSession)return;
        URL.revokeObjectURL(modelURL);
        modelURL=URL.createObjectURL(image);
        const preview=new Image();preview.src=modelURL;preview.alt=TR(body.name);stage.replaceChildren(preview);
        status.textContent=mediaText('3D-модель не загрузилась. Показано статичное изображение.','The 3D model did not load. Showing a still image.');
      }catch(_){}
    },{once:true});
    model.src=modelURL;stage.append(model);
  }catch(e){
    if(session===modelSession)status.textContent=mediaText('Проверьте файлы в разделе «Математическая точность».','Check the files under Mathematical accuracy.')+' · '+String(e&&e.message||e).slice(0,80);
  }
}
$('nasaMinus').onclick=()=>$('nasaContent').querySelector('model-viewer')?.zoom(-2);
$('nasaPlus').onclick=()=>$('nasaContent').querySelector('model-viewer')?.zoom(2);
$('nasaBack').onclick=()=>{
  showDock(null);
  if(modelFocus?.isConnected&&modelFocus.getClientRects().length)modelFocus.focus();
  else $('dsys').focus();
};
function initGL(){
  if(!GL)return false;
  const sh=(t,s)=>{const o=GL.createShader(t);GL.shaderSource(o,s);GL.compileShader(o);if(!GL.getShaderParameter(o,GL.COMPILE_STATUS)){console.warn(GL.getShaderInfoLog(o));return null;}return o;};
  const v=sh(GL.VERTEX_SHADER,VS),f=sh(GL.FRAGMENT_SHADER,FS);if(!v||!f)return false;
  const p=GL.createProgram();GL.attachShader(p,v);GL.attachShader(p,f);GL.linkProgram(p);
  if(!GL.getProgramParameter(p,GL.LINK_STATUS)){console.warn(GL.getProgramInfoLog(p));return false;}
  GLP=p;GL.useProgram(p);
  for(const n of ['uC','uR','uRes','uK','uSp','uOct','uC1','uC2','uC3','uL','uAxis','uP','uGlow','uAtm','uEl','uSpin','uTime','uZm','uZon','uTs','uMap','uSeed','uTx','uTx2','uTx3','uTm'])GLU[n]=GL.getUniformLocation(p,n);
  // карта материков Земли
  const mt=GL.createTexture();GL.activeTexture(GL.TEXTURE0);GL.bindTexture(GL.TEXTURE_2D,mt);
  GL.texImage2D(GL.TEXTURE_2D,0,GL.RGBA,GL.RGBA,GL.UNSIGNED_BYTE,makeEarthMapCanvas());
  GL.texParameteri(GL.TEXTURE_2D,GL.TEXTURE_MIN_FILTER,GL.LINEAR);GL.texParameteri(GL.TEXTURE_2D,GL.TEXTURE_MAG_FILTER,GL.LINEAR);
  GL.texParameteri(GL.TEXTURE_2D,GL.TEXTURE_WRAP_S,GL.REPEAT);GL.texParameteri(GL.TEXTURE_2D,GL.TEXTURE_WRAP_T,GL.CLAMP_TO_EDGE);
  GL.uniform1i(GLU.uMap,0);
  GL.uniform1i(GLU.uTx,1);GL.uniform1i(GLU.uTx2,2);GL.uniform1i(GLU.uTx3,3);
  const generation=GLGEN;
  for(const k of TEXFILES){mediaImage('tex/'+k+'.jpg').then(im=>{
    if(generation!==GLGEN||GL.isContextLost())return;
    const tx=GL.createTexture();GL.activeTexture(GL.TEXTURE1);GL.bindTexture(GL.TEXTURE_2D,tx);
    GL.pixelStorei(GL.UNPACK_FLIP_Y_WEBGL,false);
    GL.texImage2D(GL.TEXTURE_2D,0,GL.RGBA,GL.RGBA,GL.UNSIGNED_BYTE,im);GL.generateMipmap(GL.TEXTURE_2D);
    GL.texParameteri(GL.TEXTURE_2D,GL.TEXTURE_MIN_FILTER,GL.LINEAR_MIPMAP_LINEAR);GL.texParameteri(GL.TEXTURE_2D,GL.TEXTURE_MAG_FILTER,GL.LINEAR);
    GL.texParameteri(GL.TEXTURE_2D,GL.TEXTURE_WRAP_S,GL.REPEAT);GL.texParameteri(GL.TEXTURE_2D,GL.TEXTURE_WRAP_T,GL.CLAMP_TO_EDGE);
    GL.activeTexture(GL.TEXTURE0);TEXS[k]=tx;TEXSIZE[k]=im.naturalWidth;}).catch(()=>{});}
  GLB=GL.createBuffer();GL.bindBuffer(GL.ARRAY_BUFFER,GLB);
  GL.bufferData(GL.ARRAY_BUFFER,new Float32Array([-1,-1,1,-1,-1,1,1,1]),GL.STATIC_DRAW);
  const loc=GL.getAttribLocation(p,'aP');GL.enableVertexAttribArray(loc);GL.vertexAttribPointer(loc,2,GL.FLOAT,false,0,0);
  GL.enable(GL.BLEND);GL.blendFunc(GL.ONE,GL.ONE_MINUS_SRC_ALPHA);
  return true;
}
