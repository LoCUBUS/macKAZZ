<!doctype html><html lang="de"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>KAZZ · Bewegungsstudio</title>
<style>
*{box-sizing:border-box}body{margin:5vh auto;padding:0 4vw;max-width:1180px;background:#191925;color:#f8f2e6;font:16px system-ui}header,nav,footer{display:flex;align-items:center;gap:12px;flex-wrap:wrap}h1{font:900 48px monospace;letter-spacing:-3px;margin:0 auto 0 0}b{color:#74ead1}button,select{font:inherit;border:1px solid #595969;color:inherit;background:#292938;border-radius:9px;padding:9px 14px;cursor:pointer}button:hover,select:hover{border-color:#74ead1}canvas{width:100%;display:block;border-radius:14px;image-rendering:pixelated;margin:24px 0 16px;touch-action:pan-y}footer{margin-top:22px;color:#b8b8cf}input{accent-color:#74ead1;flex:1}#info{font:15px monospace}p{line-height:1.55;color:#cccbd9}small{font:14px monospace;color:#74ead1}
</style><header><h1>KAZZ<span style="color:#ff8269">.</span></h1><small>CARLOS, FLOKI & COOKY　/　BEWEGUNGSSTUDIO</small></header>
<canvas id="stage" height="620" width="1000"></canvas>
<nav><select id="mode" aria-label="Animation"></select><button id="pause">Pause</button><button id="step">Bild +1</button><button id="flip">Wenden</button><button id="bg">Hintergrund</button><select id="speed" aria-label="Tempo"><option value="1">1 ×</option><option value=".5">½ ×</option><option value=".25">¼ ×</option></select></nav>
<footer><span id="info"></span><input id="seek" type="range" min="0" value="0" aria-label="Einzelbild"></footer><p id="hint"></p>
<script>
const M=MANIFEST, files=FILES, C=M.clips, images={}, $=s=>document.getElementById(s), cv=$('stage'),g=cv.getContext('2d'),sel=$('mode'),bar=$('seek');
const titles=['Stand','Gehen','Rennen','Hinsetzen','Sitzen','Blinzeln','Zwinkern','Hinlegen','Liegen','Blinzeln im Liegen','Einschlafen','Schlafen','Strecken','Pfotenhieb','Sprung','Landung']
for(let [id,label] of [['auto','Ablauf'],['mouse','Maus verfolgen'],...Object.keys(C).map((k,i)=>[k,titles[i]])])sel.add(new Option(label,id))
const story=['sit','wink','sit','-sitDown','walk','walk','stand','play','run','jump','land','stretch','lieDown','loafBlink','doze','sleep','sleep','-doze','-lieDown','sitDown']
let dark=false,paused=false,dir=1,scene=0,t=0,last=0,aim=500,x=300,stepCount=0,face=1,move='stand',active='sit',frame=0
function reset(){scene=0;t=0;stepCount=0;move='stand';x=300;paused=false;$('pause').textContent='Pause'
$('hint').textContent=sel.value=='mouse'?'Bewege den Zeiger über die Fläche. Alle drei Katzen folgen seiner horizontalen Position auf getrennten Bahnen.':sel.value=='auto'?'Von oben nach unten siehst du Carlos, Floki und Cooky. Der Ablauf zeigt die Posen am festen Anker. Wähle „Maus verfolgen“ für die Bewegung im Raum.':'Die Vorschau wiederholt den Clip zur Kontrolle. Die Linie markiert die Standfläche. Mit dem Regler prüfst du einzelne Bilder.'}
sel.onchange=reset;reset()
$('flip').onclick=()=>dir*=-1;$('bg').onclick=()=>dark=!dark
function hold(v){paused=v;$('pause').textContent=v?'Weiter':'Pause'}
$('pause').onclick=()=>hold(!paused)
function seek(i){if(sel.value=="mouse"||sel.value=="auto")sel.value=active;hold(true);t=C[active].ms.slice(0,i).reduce((a,b)=>a+b,0);$('hint').textContent='Einzelbildansicht · Mit „Weiter“ startest du den gewählten Clip.'}
bar.oninput=()=>seek(+bar.value);$('step').onclick=()=>seek((frame+1)%C[active].ms.length)
cv.onpointermove=e=>aim=Math.max(85,Math.min(915,(e.clientX-cv.getBoundingClientRect().left)*1000/cv.clientWidth))
function draw(now){
let dt=paused?0:Math.min(80,now-last)*Number($('speed').value);last=now;t+=dt
let mouse=sel.value=='mouse',auto=sel.value=='auto'
if(mouse&&!paused){
 let dist=aim-x, m=Math.abs(dist)<(move=='stand'?46:30)?'stand':Math.abs(dist)>(move=='run'?140:230)?'run':'walk'
 if(m!=move){move=m;t=0;stepCount=0}
 if(m!="stand"){face=Math.sign(dist);while(t>=C[m].ms[0]){t-=C[m].ms[0];x+=face*C[m].dx;stepCount=(stepCount+1)%8}}
}
let name=auto?story[scene]:mouse?move:sel.value
function duration(n){return C[n.replace('-','')].ms.reduce((a,b)=>a+b)}
if(t>=duration(name)){t%=duration(name);if(auto){scene=(scene+1)%story.length;name=story[scene]}}
active=name.replace('-','');let b=C[active],elapsed=name.startsWith('-')?duration(name)-t-.001:t,idx=0
while(idx<b.ms.length-1&&elapsed>=b.ms[idx])elapsed-=b.ms[idx++]
frame=mouse?stepCount:idx;bar.max=b.ms.length-1;bar.value=frame
$('info').textContent=active+'  /  '+String(frame).padStart(2,'0')+'  ·  '+b.ms[frame]+' ms'
g.imageSmoothingEnabled=false;g.fillStyle=dark?'#424259':'#f6efe0';g.fillRect(0,0,1000,620)
for(let k=0;k<M.cats.length;k++){
 let cat=M.cats[k],y=190+k*200,d=mouse?face:dir,X=mouse?x:500
 g.fillStyle=dark?'#70708b':'#d6cbb9';g.fillRect(0,y,1000,2)
 g.fillStyle=dark?'#fff':'#514652';g.font='bold 17px monospace';g.fillText(cat.toUpperCase(),24,y-148)
 let src=b.sheet.replace('{cat}',cat).replace('{dir}',d==1?'R':'L')
 if(active=='play'){let delta=Math.max(0,t-345),shift=Math.round(0.52*delta-.0006*delta*delta);g.drawImage(images[M.toy.sheet],(Math.floor(shift/8)%4)*48,0,48,48,X+d*(92+shift)-24,y-44-Math.round(18*Math.sin(Math.PI*delta/315)),48,48)}
 g.drawImage(images[src],frame*160,0,160,160,X-80,y-148,160,160)
}
requestAnimationFrame(draw)}
Promise.all(Object.entries(files).map(([k,v])=>{let im=images[k]=new Image;im.src='data:image/png;base64,'+v;return im.decode()})).then(()=>requestAnimationFrame(draw))
</script></html>
