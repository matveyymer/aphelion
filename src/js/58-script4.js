
// Календарь космических событий: считается прямо на устройстве (без сети).
// Луна — основные члены ряда Меуса (ошибка по времени ≈ 10–30 минут), планеты — элементы Стэндиша (как в приложении), Солнце — низкоточная формула (0,01°).
(function(G){
const D2R=Math.PI/180,R2D=180/Math.PI,J2000=Date.UTC(2000,0,1,12,0,0),DAY=86400000;
const Tof=ms=>(ms-J2000)/DAY/36525, norm=x=>{x%=360;return x<0?x+360:x;}, sig=x=>{x=norm(x);return x>180?x-360:x;};
const sin=Math.sin,cos=Math.cos;
function sunLon(T){const L0=280.46646+36000.76983*T,M=(357.52911+35999.05029*T)*D2R,C=1.914602*sin(M)+.019993*sin(2*M)+.000289*sin(3*M);return norm(L0+C-.00569-.00478*sin((125.04-1934.136*T)*D2R));}
function moon(T){
  const Lp=218.3164477+481267.88123421*T,D=(297.8501921+445267.1114034*T)*D2R,M=(357.5291092+35999.0502909*T)*D2R,Mp=(134.9633964+477198.8675055*T)*D2R,F=(93.272095+483202.0175233*T)*D2R;
  const lon=Lp+6.288774*sin(Mp)+1.274027*sin(2*D-Mp)+.658314*sin(2*D)+.213618*sin(2*Mp)-.185116*sin(M)-.114332*sin(2*F)+.058793*sin(2*D-2*Mp)+.057066*sin(2*D-M-Mp)+.053322*sin(2*D+Mp)+.045758*sin(2*D-M)-.040923*sin(M-Mp)-.034720*sin(D)-.030383*sin(M+Mp)+.015327*sin(2*D-2*F)-.012528*sin(Mp+2*F)+.010980*sin(Mp-2*F)+.010675*sin(4*D-Mp)+.010034*sin(3*Mp)+.008548*sin(4*D-2*Mp)-.007888*sin(2*D+M-Mp)-.006766*sin(2*D+M)-.005163*sin(D-Mp)+.004987*sin(D+M)+.004036*sin(2*D-M+Mp)+.003994*sin(2*Mp+2*D)+.003861*sin(4*D)+.003665*sin(2*D-3*Mp);
  const lat=5.128122*sin(F)+.280602*sin(Mp+F)+.277693*sin(Mp-F)+.173237*sin(2*D-F)+.055413*sin(2*D-Mp+F)+.046271*sin(2*D-Mp-F)+.032573*sin(2*D+F)+.017198*sin(2*Mp+F)+.009266*sin(2*D+Mp-F)+.008822*sin(2*Mp-F)+.008216*sin(2*D-M-F)+.004324*sin(2*D-2*Mp-F)+.0042*sin(2*D+Mp+F);
  const r=385000.56-20905.355*cos(Mp)-3699.111*cos(2*D-Mp)-2955.968*cos(2*D)-569.925*cos(2*Mp)+48.888*cos(M)-3.149*cos(2*F)+246.158*cos(2*D-2*Mp)-152.138*cos(2*D-M-Mp)-170.733*cos(2*D+Mp)-204.586*cos(2*D-M)-129.62*cos(M-Mp)+108.743*cos(D)+104.755*cos(M+Mp);
  return {lon:norm(lon),lat,r};}
// планеты: a,e,L,w(долгота перигелия) на J2000 + I,N(узел),Lr,wr,nr — скорости за век
const EL={
 mercury:[.38709927,.20563593,252.2503235,77.45779628,7.00497902,48.33076593,149472.67411175,.16047689,-.12534081],
 venus:[.72333566,.00677672,181.9790995,131.60246718,3.39467605,76.67984255,58517.81538729,.00268329,-.27769418],
 earth:[1.00000261,.01671123,100.46457166,102.93768193,-.00001531,0,35999.37244981,.32327364,0],
 mars:[1.52371034,.0933941,-4.55343205,-23.94362959,1.84969142,49.55953891,19140.30268499,.44441088,-.29257343],
 jupiter:[5.202887,.04838624,34.39644051,14.72847983,1.30439695,100.47390909,3034.74612775,.21252668,.20469106],
 saturn:[9.53667594,.05386179,49.95424423,92.59887831,2.48599187,113.66242448,1222.49362201,-.41897216,-.28867794],
 uranus:[19.18916464,.04725744,313.23810451,170.9542763,.77263783,74.01692503,428.48202785,.40805281,.04240589],
 neptune:[30.06992276,.00859048,-55.12002969,44.96476227,1.77004347,131.78422574,218.45945325,-.32241464,-.00508664]};
function helio(n,T){const [a,e,L0,w0,I,N0,Lr,wr,nr]=EL[n],L=L0+Lr*T,w=w0+wr*T,N=N0+nr*T,M=norm(L-w)*D2R,om=(w-N)*D2R,Nr=N*D2R,Ir=I*D2R;
  let E=M+e*sin(M);for(let i=0;i<8;i++)E-=(E-e*sin(E)-M)/(1-e*cos(E));
  const x=a*(cos(E)-e),y=a*Math.sqrt(1-e*e)*sin(E),cw=cos(om),sw=sin(om),cN=cos(Nr),sN=sin(Nr),ci=cos(Ir),si=sin(Ir);
  return [x*(cw*cN-sw*sN*ci)-y*(sw*cN+cw*sN*ci),x*(cw*sN+sw*cN*ci)-y*(sw*sN-cw*cN*ci),(x*sw+y*cw)*si];}
function geo(n,T){const p=helio(n,T),e=helio('earth',T),v=[p[0]-e[0],p[1]-e[1],p[2]-e[2]],d=Math.hypot(v[0],v[1],v[2]);
  return {lon:norm(Math.atan2(v[1],v[0])*R2D),lat:Math.asin(v[2]/d)*R2D,d,sunLon:norm(Math.atan2(-e[1],-e[0])*R2D)};}
function root(f,a,b){let fa=f(a);for(let i=0;i<40&&b-a>30000;i++){const m=(a+b)/2,fm=f(m);if((fa<=0)===(fm<=0)){a=m;fa=fm;}else b=m;}return (a+b)/2;}
function parabolaMax(f,t,h){const a=f(t-h),b=f(t),c=f(t+h),den=a-2*b+c;return den===0?t:t+h*(a-c)/(2*den);}

const L=(ru,en)=>({ru,en});
function phases(t0,t1){const out=[],NAMES=[L('Новолуние','New Moon'),L('Первая четверть','First quarter Moon'),L('Полнолуние','Full Moon'),L('Последняя четверть','Last quarter Moon')];
  const f=k=>ms=>{const T=Tof(ms);return sig(moon(T).lon-sunLon(T)-k*90);};
  for(let k=0;k<4;k++){const g=f(k);let a=t0-DAY,ga=g(a);for(let t=t0;t<=t1+DAY;t+=6*3600000){const gb=g(t);if(ga<0&&gb>=0&&gb-ga<90){const m=root(g,a,t);if(m>=t0&&m<=t1)out.push({t:m,k,name:NAMES[k]});}a=t;ga=gb;}}
  return out.sort((x,y)=>x.t-y.t);}
function fmtKm(r){return Math.round(r/1000)*1000;}
// Greatest eclipse, 2001–2100. Fred Espenak and Jean Meeus, NASA/GSFC five-millennium catalogs.
// https://eclipse.gsfc.nasa.gov/SEcat5/SE2001-2100.html
// https://eclipse.gsfc.nasa.gov/LEcat5/LE2001-2100.html
// The values are Unix seconds, converted from dynamical time using the tabulated delta T.
const ECLIPSES=[
  [979071636,"LT"],[993125022,"ST"],[994344919,"LP"],[1008363117,"SA"],[1009708158,"LN"],[1022414602,"LN"],
  [1023752658,"SA"],[1024954029,"LN"],[1037756796,"LN"],[1038987072,"ST"],[1053056409,"LT"],[1054354098,"SA"],
  [1068340714,"LT"],[1069627758,"ST"],[1082381640,"SP"],[1083702612,"LT"],[1097722758,"SP"],[1098932646,"LT"],
  [1112992546,"SH"],[1114336490,"LN"],[1128335502,"SA"],[1129550602,"LP"],[1142380049,"LN"],[1143627078,"ST"],
  [1157655080,"LP"],[1158925211,"SA"],[1172964054,"LT"],[1174271512,"SP"],[1188297441,"LT"],[1189513878,"SP"],
  [1202356504,"SA"],[1203564363,"LT"],[1217586066,"ST"],[1218921006,"LP"],[1232956719,"SA"],[1234190296,"LN"],
  [1246959517,"LN"],[1248230119,"ST"],[1249519152,"LN"],[1262287359,"LP"],[1263539192,"SA"],[1277552307,"LP"],
  [1278876811,"ST"],[1292919417,"LT"],[1294131035,"SP"],[1306962971,"SP"],[1308168756,"LT"],[1309509503,"SP"],
  [1322202016,"SP"],[1323527508,"LT"],[1337557966,"SA"],[1338807792,"LP"],[1352844707,"ST"],[1354113179,"LN"],
  [1366920450,"LP"],[1368145512,"SA"],[1369454998,"LN"],[1382140217,"LN"],[1383482788,"SH"],[1397547939,"LT"],
  [1398751404,"SA"],[1412765675,"LT"],[1414100670,"SP"],[1426844738,"ST"],[1428148815,"LT"],[1442127250,"SP"],
  [1443408428,"LT"],[1457488629,"ST"],[1458733631,"LN"],[1472720812,"SA"],[1474052057,"LN"],[1486773833,"LN"],
  [1488120803,"SA"],[1502130028,"LP"],[1503339930,"ST"],[1517405389,"LT"],[1518727882,"SP"],[1531450865,"SP"],
  [1532722903,"LT"],[1533980777,"SP"],[1546738887,"SP"],[1548047536,"LT"],[1562095376,"ST"],[1563312644,"LP"],
  [1577337461,"SA"],[1578683399,"LN"],[1591385102,"LN"],[1592721603,"SA"],[1593923400,"LN"],[1606729369,"LN"],
  [1607962407,"ST"],[1622027921,"LT"],[1623321715,"SA"],[1637312573,"LP"],[1638603205,"ST"],[1651351283,"SP"],
  [1652674289,"LT"],[1666695607,"SP"],[1667905149,"LT"],[1681964203,"SH"],[1683307372,"LN"],[1697306367,"SA"],
  [1698524044,"LP"],[1711350765,"LN"],[1712600235,"ST"],[1726627451,"LP"],[1727894699,"SA"],[1741935521,"LT"],
  [1743245241,"SP"],[1757268703,"LT"],[1758483709,"SP"],[1771330311,"SA"],[1772537617,"LT"],[1786556751,"ST"],
  [1787890369,"LP"],[1801929572,"SA"],[1803165170,"LN"],[1815926573,"LN"],[1817201194,"ST"],[1818486823,"LN"],
  [1831263177,"LP"],[1832512063,"SA"],[1846520380,"LP"],[1847847323,"ST"],[1861894318,"LT"],[1863105151,"SP"],
  [1875931496,"SP"],[1877138525,"LT"],[1878478562,"SP"],[1891177361,"SP"],[1892500914,"LT"],[1906525675,"SA"],
  [1907778796,"LP"],[1921819819,"ST"],[1923085653,"LN"],[1935892244,"LN"],[1937114086,"SA"],[1938426239,"LN"],
  [1951112726,"LN"],[1952456772,"SH"],[1966518812,"LT"],[1967721923,"SA"],[1981738941,"LT"],[1983072774,"SP"],
  [1995818476,"ST"],[1997118751,"LT"],[2011096391,"SP"],[2012381703,"LT"],[2026462645,"ST"],[2027703939,"LN"],
  [2041690687,"SA"],[2043024376,"LP"],[2055747891,"LN"],[2057094273,"SA"],[2071098654,"LP"],[2072310925,"ST"],
  [2086380704,"LT"],[2087700327,"SP"],[2100421844,"SP"],[2101690270,"LT"],[2102952263,"SP"],[2115712053,"SP"],
  [2117023216,"LT"],[2131065553,"ST"],[2132280510,"LP"],[2146311948,"SA"],[2147658509,"LN"],[2160355419,"LN"],
  [2161690291,"SA"],[2162892872,"LN"],[2175702216,"LN"],[2176937926,"ST"],[2190999181,"LP"],[2192289090,"SA"],
  [2206284903,"LP"],[2207578941,"ST"],[2220320497,"SP"],[2221645497,"LT"],[2235668857,"SP"],[2236878195,"LT"],
  [2250935455,"ST"],[2252277697,"LP"],[2266277696,"SA"],[2267498019,"LP"],[2280320925,"LN"],[2281572964,"ST"],
  [2295600260,"LN"],[2296864755,"SA"],[2310906637,"LT"],[2312218582,"ST"],[2326240222,"LT"],[2327454021,"SA"],
  [2340303791,"SA"],[2341510625,"LT"],[2355527734,"ST"],[2356859956,"LT"],[2370902078,"SA"],[2372139717,"LN"],
  [2386172470,"ST"],[2387454801,"LN"],[2400238867,"LP"],[2401484696,"SA"],[2415488675,"LP"],[2416817983,"ST"],
  [2430869084,"LT"],[2432079108,"SP"],[2444899860,"SP"],[2446108454,"LT"],[2447447686,"SP"],[2460152921,"SP"],
  [2461474344,"LT"],[2475493041,"SA"],[2476749656,"LP"],[2490795235,"ST"],[2492058376,"LN"],[2504863507,"LN"],
  [2506082307,"SA"],[2507397160,"LN"],[2520085838,"LN"],[2521431135,"SH"],[2535489028,"LT"],[2536692076,"SH"],
  [2550712812,"LT"],[2552045358,"SP"],[2564791744,"SP"],[2566088092,"LT"],[2580066038,"SP"],[2581355413,"LT"],
  [2595436216,"ST"],[2596673788,"LN"],[2610661052,"SA"],[2611997059,"LP"],[2624721631,"LN"],[2626067200,"SA"],
  [2640067450,"LN"],[2641282349,"ST"],[2655355786,"LT"],[2656672319,"SP"],[2669392940,"SP"],[2670657888,"LT"],
  [2671924072,"SP"],[2684685142,"SP"],[2685998674,"LT"],[2700035766,"ST"],[2701248694,"LP"],[2715286500,"SA"],
  [2716633461,"LN"],[2729325683,"LN"],[2730658813,"SA"],[2731862498,"LN"],[2744675229,"LN"],[2745913565,"ST"],
  [2759970272,"LP"],[2761256307,"SA"],[2775257509,"LP"],[2776554766,"ST"],[2789289455,"SP"],[2790616438,"LT"],
  [2791844265,"SP"],[2804642476,"SP"],[2805851667,"LT"],[2819906424,"ST"],[2821247623,"LP"],[2835249382,"SA"],
  [2836472383,"LP"],[2849290510,"LN"],[2850545286,"ST"],[2864573497,"LN"],[2865835335,"SA"],[2867112140,"LN"],
  [2879877129,"LT"],[2881191293,"ST"],[2895212176,"LT"],[2896425013,"SA"],[2909276658,"SP"],[2910483112,"LT"],
  [2924499148,"SP"],[2925829923,"LT"],[2939874090,"SA"],[2941113829,"LP"],[2955144010,"ST"],[2956423151,"LN"],
  [2969214415,"LP"],[2970457101,"SA"],[2984457045,"LP"],[2985788643,"ST"],[2999843814,"LT"],[3001053022,"SP"],
  [3013867907,"SP"],[3015078395,"LT"],[3016416732,"SP"],[3029128670,"SP"],[3030447761,"LT"],[3044460221,"SA"],
  [3045720502,"LP"],[3059770892,"ST"],[3061031282,"LN"],[3073834439,"LN"],[3075050417,"SA"],[3076367937,"LN"],
  [3089059352,"LN"],[3090405693,"SH"],[3104458806,"LP"],[3105662068,"ST"],[3119687088,"LT"],[3121018218,"SP"],
  [3133764536,"SP"],[3135056864,"LT"],[3136297865,"SP"],[3149036262,"SP"],[3150329572,"LT"],[3164409234,"ST"],
  [3165643149,"LN"],[3179632001,"SA"],[3180970135,"LP"],[3193694932,"LN"],[3195039528,"SA"],[3209036603,"LN"],
  [3210254289,"ST"],[3224330447,"LT"],[3225643691,"SP"],[3239625801,"LT"],[3240896219,"ST"],[3253658017,"SP"],
  [3254973751,"LT"],[3269005980,"ST"],[3270217218,"LT"],[3284260911,"SA"],[3285608014,"LN"],[3298295953,"LN"],
  [3299627287,"SA"],[3300832418,"LN"],[3313648357,"LN"],[3314889218,"ST"],[3328941188,"LP"],[3330223397,"SA"],
  [3344230407,"LP"],[3345530699,"ST"],[3358258133,"SP"],[3359587038,"LT"],[3360811694,"SP"],[3373616431,"SP"],
  [3374825541,"LT"],[3388877014,"ST"],[3390217041,"LP"],[3404221524,"SA"],[3405447201,"LP"],[3418259591,"LN"],
  [3419517262,"ST"],[3433547129,"LN"],[3434806390,"SA"],[3436087050,"LN"],[3448847290,"LP"],[3450163658,"ST"],
  [3464184474,"LT"],[3465396525,"SA"],[3478249058,"SP"],[3479455261,"LT"],[3493470931,"SP"],[3494800204,"LT"],
  [3508845652,"SA"],[3510087562,"LP"],[3524115891,"ST"],[3525391965,"LN"],[3538189598,"LP"],[3539429058,"SA"],
  [3553425839,"LN"],[3554759618,"ST"],[3568818242,"LT"],[3570026632,"SP"],[3582835898,"SP"],[3584048569,"LT"],
  [3585385916,"SP"],[3598104458,"SP"],[3599421014,"LT"],[3613427259,"SA"],[3614691364,"LP"],[3628746660,"ST"],
  [3630004181,"LN"],[3642804887,"LN"],[3644018307,"SA"],[3645338511,"LN"],[3658033365,"LN"],[3659380498,"SA"],
  [3673428056,"LP"],[3674631863,"ST"],[3688661810,"LP"],[3689991363,"SP"],[3702736909,"SP"],[3704025147,"LT"],
  [3705269061,"SP"],[3718007043,"SP"],[3719304159,"LT"],[3733381734,"ST"],[3734612035,"LP"],[3748603508,"SA"],
  [3749943623,"LP"],[3762667876,"LN"],[3764011304,"SA"],[3778006098,"LN"],[3779226744,"ST"],[3793304731,"LT"],
  [3794614508,"SP"],[3808594168,"LT"],[3809868815,"ST"],[3822630698,"SP"],[3823948520,"LT"],[3837976300,"ST"],
  [3839186122,"LT"],[3853235236,"SA"],[3854582275,"LN"],[3867266333,"LN"],[3868595788,"SA"],[3869802654,"LN"],
  [3882621417,"LN"],[3883864750,"ST"],[3897912071,"LP"],[3899190537,"SA"],[3913203418,"LP"],[3914506554,"ST"],
  [3927226741,"SP"],[3928557527,"LT"],[3929779285,"SP"],[3942590565,"SP"],[3943799601,"LT"],[3957847468,"ST"],
  [3959186219,"LP"],[3973193984,"SA"],[3974422309,"LP"],[3987228088,"LN"],[3988488840,"ST"],[3989788827,"LN"],
  [4002521228,"LN"],[4003777980,"SA"],[4005062347,"LN"],[4017816901,"LP"],[4019135475,"ST"],[4033157258,"LT"],
  [4034368688,"SA"],[4047220753,"SP"],[4048426890,"LT"],[4062443277,"SP"],[4063770998,"LT"],[4064985171,"SP"],
  [4077816671,"SA"],[4079060855,"LP"],[4093088071,"ST"],[4094361196,"LN"],[4107164508,"LN"],[4108400688,"SA"],
  [4122394894,"LN"],[4123730756,"ST"]
];
const ECLIPSE_NAMES={
  SP:L('Частное солнечное затмение','Partial solar eclipse'),
  ST:L('Полное солнечное затмение','Total solar eclipse'),
  SA:L('Кольцевое солнечное затмение','Annular solar eclipse'),
  SH:L('Гибридное солнечное затмение','Hybrid solar eclipse'),
  LN:L('Полутеневое лунное затмение','Penumbral lunar eclipse'),
  LP:L('Частное лунное затмение','Partial lunar eclipse'),
  LT:L('Полное лунное затмение','Total lunar eclipse')
};
function eclipseEvents(t0,t1,out){
  for(const [seconds,type] of ECLIPSES){
    const t=seconds*1000;
    if(t<t0||t>t1)continue;
    const body=type[0]==='S'
      ?L('Момент максимума затмения по каталогу NASA. Видимость зависит от места наблюдения. Не смотрите на Солнце без защиты.','Greatest eclipse, from the NASA catalog. Visibility depends on location. Never look at the Sun unprotected.')
      :L('Момент максимума затмения по каталогу NASA. Для наблюдения Луна должна быть над горизонтом.','Greatest eclipse, from the NASA catalog. The Moon must be above your horizon.');
    out.push({t,kind:'eclipse',title:ECLIPSE_NAMES[type],body});
  }
}
function moonEvents(t0,t1,out){
  for(const p of phases(t0,t1)){
    const m=moon(Tof(p.t));
    out.push({t:p.t,kind:'moon',title:p.name,body:L('Фаза Луны.','Moon phase.')});
    if(p.k===2&&m.r<361500)out.push({t:p.t,kind:'super',title:L('Суперлуние','Supermoon'),body:L('Полная Луна у перигея: до '+fmtKm(m.r)/1000+' тыс. км от Земли, диск крупнее и ярче обычного.','Full Moon near perigee: '+fmtKm(m.r)/1000+'k km from Earth, a bit larger and brighter.')});
  }
}
function seasonEvents(t0,t1,out){
  const NM=[[L('Весеннее равноденствие','March equinox'),0],[L('Летнее солнцестояние','June solstice'),90],[L('Осеннее равноденствие','September equinox'),180],[L('Зимнее солнцестояние','December solstice'),270]];
  for(const [name,k] of NM){const g=ms=>sig(sunLon(Tof(ms))-k);let a=t0-DAY,ga=g(a);for(let t=t0;t<=t1+DAY;t+=DAY){const gb=g(t);if(ga<0&&gb>=0&&gb-ga<90){const m=root(g,a,t);if(m>=t0&&m<=t1)out.push({t:m,kind:'season',title:name,body:L('Астрономическое начало сезона (северное полушарие).','Astronomical start of the season (northern hemisphere).')});}a=t;ga=gb;}}
  for(const [k,name,bd] of [[0,L('Перигелий Земли','Earth at perihelion'),L('Земля в ближайшей точке орбиты к Солнцу (≈ 147,1 млн км). Дата приблизительная, ±1–2 суток.','Earth at its closest to the Sun (≈147.1M km). Date approximate, ±1–2 days.')],[180,L('Афелий Земли','Earth at aphelion'),L('Земля в самой дальней точке орбиты от Солнца (≈ 152,1 млн км). Дата приблизительная, ±1–2 суток.','Earth at its farthest from the Sun (≈152.1M km). Date approximate, ±1–2 days.')]]){
    const g=ms=>sig(35999.05029*Tof(ms)+357.52911-k);let a=t0-DAY,ga=g(a);for(let t=t0;t<=t1+DAY;t+=DAY){const gb=g(t);if(ga<0&&gb>=0&&gb-ga<90){const m=root(g,a,t);if(m>=t0&&m<=t1)out.push({t:m,kind:'apsis',title:name,body:bd});}a=t;ga=gb;}}}
const PN={mercury:L('Меркурий','Mercury'),venus:L('Венера','Venus'),mars:L('Марс','Mars'),jupiter:L('Юпитер','Jupiter'),saturn:L('Сатурн','Saturn'),uranus:L('Уран','Uranus'),neptune:L('Нептун','Neptune')};
const PG={mercury:['Меркурия','Mercury'],venus:['Венеры','Venus'],mars:['Марса','Mars'],jupiter:['Юпитера','Jupiter'],saturn:['Сатурна','Saturn'],uranus:['Урана','Uranus'],neptune:['Нептуна','Neptune']};
function planetEvents(t0,t1,out){
  const el=(n,ms)=>{const T=Tof(ms),g=geo(n,T);return sig(g.lon-g.sunLon);};
  for(const n of ['mars','jupiter','saturn','uranus','neptune']){
    const g=ms=>{const e=el(n,ms);return e>=0?e-180:e+180;}; // ноль при элонгации ±180°
    let a=t0-2*DAY,ga=g(a);for(let t=t0;t<=t1+2*DAY;t+=2*DAY){const gb=g(t);if(ga*gb<=0&&Math.abs(ga)<90&&Math.abs(gb)<90){const m=root(g,a,t);if(m>=t0&&m<=t1){const d=geo(n,Tof(m)).d;out.push({t:m,kind:'planet',title:L('Противостояние: '+PN[n].ru,'Opposition: '+PN[n].en),body:L(PG[n][0]+' в противостоянии: виден большую часть ночи, расстояние до Земли в этот момент — '+d.toFixed(2).replace('.',',')+' а.е. Хорошее время для наблюдений.',PG[n][1]+' at opposition: visible for most of the night, with an Earth distance of '+d.toFixed(2)+' AU. A good time to observe.')});}}a=t;ga=gb;}}
  for(const n of ['mercury','venus']){
    const step=DAY,ab=ms=>Math.abs(el(n,ms));
    for(let t=t0;t<=t1;t+=step){const v0=ab(t-step),v1=ab(t),v2=ab(t+step);if(v1>v0&&v1>=v2&&v1>10){const m=parabolaMax(ab,t,step);if(m>=t0&&m<=t1){const e=el(n,m),east=e>0;out.push({t:m,kind:'planet',title:L('Наибольшая элонгация: '+PN[n].ru,'Greatest elongation: '+PN[n].en),body:L(PG[n][0]+' на '+ab(m).toFixed(0)+'° от Солнца, '+(east?'вечерняя видимость, после заката на западе':'утренняя видимость, перед рассветом на востоке')+'.',PG[n][1]+' '+ab(m).toFixed(0)+'° from the Sun, '+(east?'evening sky, west after sunset':'morning sky, east before sunrise')+'.')});}}}
    // нижнее соединение
    const g=ms=>{const T=Tof(ms),gg=geo(n,T),e=sig(gg.lon-gg.sunLon);return e;},near=ms=>geo(n,Tof(ms)).d<1;
    let a=t0-DAY,ga=g(a);for(let t=t0;t<=t1+DAY;t+=DAY){const gb=g(t);if(ga*gb<=0&&Math.abs(ga)<20&&Math.abs(gb)<20){const m=root(g,a,t);if(m>=t0&&m<=t1&&near(m))out.push({t:m,kind:'planet',title:L('Нижнее соединение: '+PN[n].ru,'Inferior conjunction: '+PN[n].en),body:L(PG[n][0]+' проходит между Землёй и Солнцем и на несколько дней пропадает из вида.',PG[n][1]+' passes between Earth and the Sun and disappears from view for days.')});}a=t;ga=gb;}}
  // сближения планет
  const names=['mercury','venus','mars','jupiter','saturn'];
  for(let i=0;i<names.length;i++)for(let j=i+1;j<names.length;j++){const A=names[i],B=names[j];
    const sep=ms=>{const T=Tof(ms),a=geo(A,T),b=geo(B,T),dl=Math.abs(sig(a.lon-b.lon))*cos((a.lat+b.lat)/2*D2R),db=a.lat-b.lat;return Math.hypot(dl,db);};
    for(let t=t0;t<=t1;t+=DAY){const s0=sep(t-DAY),s1=sep(t),s2=sep(t+DAY);if(s1<s0&&s1<=s2&&s1<1.6){const neg=ms=>-sep(ms),m=parabolaMax(neg,t,DAY);if(m<t0||m>t1)continue;const T=Tof(m),a=geo(A,T),sunEl=Math.abs(sig(a.lon-a.sunLon));if(sunEl<25)continue;const s=sep(m);
      out.push({t:m,kind:'conj',title:L('Сближение: '+PN[A].ru+' и '+PN[B].ru,'Conjunction: '+PN[A].en+' & '+PN[B].en),body:L('Планеты на небе в '+s.toFixed(1).replace('.',',')+'° друг от друга. Ищите рядом, пока небо тёмное.','The planets are '+s.toFixed(1)+'° apart in the sky. Look for them together in the dark.')});}}}
}
// пики метеорных потоков (даты почти не меняются из года в год)
const METEORS=[[1,4,'Квадрантиды','Quadrantids',80],[4,22,'Лириды','Lyrids',18],[5,6,'η-Аквариды','η-Aquariids',50],[7,30,'δ-Аквариды','δ-Aquariids',25],[8,12,'Персеиды','Perseids',100],[10,8,'Дракониды','Draconids',10],[10,21,'Орионииды','Orionids',20],[11,17,'Леониды','Leonids',15],[12,14,'Геминиды','Geminids',150],[12,22,'Урсиды','Ursids',10]];
function meteorEvents(t0,t1,out){const y0=new Date(t0).getUTCFullYear(),y1=new Date(t1).getUTCFullYear();
  for(let y=y0;y<=y1;y++)for(const [mo,d,ru,en,zhr] of METEORS){const t=Date.UTC(y,mo-1,d,2,0,0);if(t>=t0&&t<=t1)out.push({t,kind:'meteor',title:L('Метеорный поток: '+ru,'Meteor shower: '+en),body:L('Дата пика ориентировочная. До '+zhr+' метеоров в час при тёмном небе. Смотрите после полуночи вдали от огней.','Approximate peak date. Up to '+zhr+' meteors/hour under dark skies. Look after midnight, away from city lights.')});}}
function list(t0,t1,kinds){const out=[];eclipseEvents(t0,t1,out);moonEvents(t0,t1,out);seasonEvents(t0,t1,out);planetEvents(t0,t1,out);meteorEvents(t0,t1,out);
  return out.filter(e=>!kinds||kinds.includes(e.kind)).sort((a,b)=>a.t-b.t);}
G.AphEvents={list,KINDS:['eclipse','planet','conj','season','apsis','meteor','super','moon'],_moon:moon,_sun:sunLon,_geo:geo};
})(typeof window!=='undefined'?window:globalThis);

