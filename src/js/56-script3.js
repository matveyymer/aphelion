
// включаем блюр под строкой состояния только на устройствах с вырезом/статус-баром (safe area сверху > 0)
(function(){try{const p=document.createElement('div');p.style.cssText='position:fixed;left:0;top:0;width:1px;height:1px;visibility:hidden;padding-top:var(--sat,0px)';document.body.appendChild(p);
  const v=parseFloat(getComputedStyle(p).paddingTop)||0;p.remove();if(v>0)document.documentElement.classList.add('sbb');}catch(e){}})();
