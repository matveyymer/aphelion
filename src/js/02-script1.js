
window.__V=199;
(function(){
  const trialKey='aph_boot_trial',goodKey='aph_ota_ok';
  try {
    const update=JSON.parse(localStorage.getItem('aph_ota')||'null');
    if(window.__OTA_USED===1){
      if(update?.v===window.__V)window.__OTA_CONFIRM=()=>{
        window.__OTA_CONFIRM=null;
        try{
          // Don't clear a newer download's markers if it replaced this one.
          const current=JSON.parse(localStorage.getItem('aph_ota')||'null');
          if(current?.v!==window.__V)return;
          localStorage.setItem(goodKey,String(window.__V));
          localStorage.removeItem(trialKey);
          localStorage.removeItem('aph_boot'); // Bundles before v193 still use this.
        }catch(e){}
      };
      return;
    }
    if(!Number.isSafeInteger(update?.v)||update.v<=window.__V||typeof update.html!=='string')return;
    const confirmed=localStorage.getItem(goodKey)===String(update.v);
    let attempts=0;
    if(!confirmed){
      let trial=null;
      try{trial=JSON.parse(localStorage.getItem(trialKey)||'null');}catch(e){}
      if(trial?.v===update.v&&Number.isSafeInteger(trial.attempts)&&trial.attempts>0)attempts=trial.attempts;
      if(attempts>=2){
        localStorage.removeItem('aph_ota');
        localStorage.removeItem(trialKey);
        localStorage.removeItem('aph_boot');
        return;
      }
    }
    window.__OTA_PENDING=true;
    document.addEventListener('DOMContentLoaded',()=>setTimeout(()=>{
      // Count only an attempt that actually starts loading the update.
      if(!confirmed)try{localStorage.setItem(trialKey,JSON.stringify({v:update.v,attempts:attempts+1}));}catch(e){}
      window.__OTA_PENDING=false;
      window.__OTA_USED=1;
      document.open();document.write(update.html);document.close();
    },0),{once:true});
  }catch(e){}
})();
