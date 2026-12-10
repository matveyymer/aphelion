// The installed iOS shell owns its Home Screen icon. A web update alone cannot add native assets.
(function(){
  const cap=window.Capacitor;
  if(cap?.getPlatform?.()!=='ios'||!cap?.isNativePlatform?.())return;
  const settings=document.getElementById('setp');
  if(!settings)return;
  const native=cap.Plugins?.AphelionAppIcon||
    (cap.isPluginAvailable?.('AphelionAppIcon')&&typeof cap.registerPlugin==='function'?cap.registerPlugin('AphelionAppIcon'):null);
  const tr=(ru,en)=>document.documentElement.lang==='en'?en:ru;
  const choices=[
    {name:'default',src:'icon.svg',ru:'Текущий',en:'Original'},
    {name:'light',src:'icon-light.svg',ru:'Светлый',en:'Light'},
    {name:'saturn',src:'icon-saturn.svg',ru:'🪐 Сатурн',en:'🪐 Saturn'}
  ];
  const mk=(tag,cls)=>{const el=document.createElement(tag);if(cls)el.className=cls;return el;};
  const head=mk('div','mh');head.id='nativeIconTitle';head.textContent=tr('Значок приложения','App icon');
  const group=mk('div','grp native-icon-group');group.id='nativeIconGroup';
  group.setAttribute('role','radiogroup');group.setAttribute('aria-labelledby',head.id);
  const status=mk('div','note native-icon-note');status.id='nativeIconStatus';status.setAttribute('role','status');status.setAttribute('aria-live','polite');status.setAttribute('aria-atomic','true');
  group.setAttribute('aria-describedby',status.id);
  let available=false,busy=false,selected='',state='checking';
  const text=()=>({
    checking:tr('Проверяю доступные значки…','Checking available icons…'),
    old:tr('Для сменных значков нужна новая IPA, а не только обновление веб-части.','Alternate icons require a new IPA, not just a web update.'),
    active:tr('Изменится только значок на экране «Домой».','Only the Home Screen icon changes.'),
    working:tr('Меняю значок…','Changing the icon…'),
    error:tr('Не удалось сменить значок. Можно попробовать ещё раз.','Could not change the icon. You can try again.')
  })[state];
  const buttons=choices.map((choice)=>{
    const b=mk('button','native-icon-choice');b.type='button';b.dataset.icon=choice.name;
    b.setAttribute('role','radio');b.setAttribute('aria-checked','false');b.disabled=true;
    const image=mk('img');image.alt='';image.src=choice.src;image.width=38;image.height=38;image.addEventListener('error',()=>{image.hidden=true;},{once:true});
    const label=mk('span','native-icon-label'),mark=mk('span','native-icon-mark');
    mark.textContent='✓';mark.setAttribute('aria-hidden','true');mark.hidden=true;
    label.textContent=tr(choice.ru,choice.en);
    b.append(image,label,mark);group.append(b);
    b.onclick=async()=>{
      if(!available||busy||selected===choice.name)return;
      busy=true;state='working';sync();
      try{
        const current=await native.setIcon({name:choice.name});
        if(!current?.available||!choices.some(x=>x.name===current.name))throw new Error('invalid response');
        selected=current.name;state='active';
      }catch(e){state='error';}
      finally{busy=false;sync();b.focus({preventScroll:true});}
    };
    return {b,label,mark,choice};
  });
  function sync(){
    head.textContent=tr('Значок приложения','App icon');
    for(const {b,label,mark,choice} of buttons){
      const yes=selected===choice.name;
      label.textContent=tr(choice.ru,choice.en);
      b.setAttribute('aria-checked',String(yes));mark.hidden=!yes;b.disabled=!available||busy;
    }
    status.textContent=text();
  }
  group.addEventListener('keydown',e=>{
    if(!['ArrowUp','ArrowDown','ArrowLeft','ArrowRight','Home','End'].includes(e.key)||busy||!available)return;
    const ids=buttons.map(x=>x.b),i=ids.indexOf(document.activeElement);
    let j;
    if(e.key==='Home')j=0;else if(e.key==='End')j=ids.length-1;
    else j=(i+ids.length+(['ArrowUp','ArrowLeft'].includes(e.key)?-1:1))%ids.length;
    e.preventDefault();e.stopPropagation();ids[j].focus();
  });
  const updates=[...settings.querySelectorAll('.mh')].find(x=>['Обновления','Updates'].includes(x.textContent));
  for(const node of [head,group,status])settings.insertBefore(node,updates||null);
  new MutationObserver(sync).observe(document.documentElement,{attributes:true,attributeFilter:['lang']});
  if(typeof native?.getIcon!=='function'||typeof native?.setIcon!=='function'){
    state='old';sync();return;
  }
  sync();
  native.getIcon().then(res=>{
    available=res?.available===true;
    selected=available&&choices.some(x=>x.name===res.name)?res.name:'';
    state=available?'active':'old';sync();
  }).catch(()=>{state='old';sync();});
})();
