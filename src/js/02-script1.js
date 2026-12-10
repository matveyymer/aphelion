
window.__V=192;
(function(){
  try {
    const update=JSON.parse(localStorage.getItem('aph_ota')||'null');
    if(!Number.isSafeInteger(update?.v)||update.v<=window.__V||typeof update.html!=='string')return;
    if(localStorage.getItem('aph_boot')===String(update.v)){
      localStorage.removeItem('aph_ota');localStorage.removeItem('aph_boot');return;
    }
    localStorage.setItem('aph_boot',String(update.v));
    window.__OTA_PENDING=true;
    document.addEventListener('DOMContentLoaded',()=>setTimeout(()=>{
      window.__OTA_PENDING=false;
      window.__OTA_USED=1;
      document.open();document.write(update.html);document.close();
    },0),{once:true});
  }catch(e){}
})();
