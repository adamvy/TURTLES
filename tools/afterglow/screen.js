const $ = id => document.getElementById(id);
const keys = $('keys'), film = $('film'), guide = $('guide');
const focusKeys = () => keys.focus({preventScroll:true});
const worker = new Worker('arm.js');
const ctx = $('display').getContext('2d');
let transcript = '', queue = '', pending = 'boot', running = false, started;
function receive(s) {
  for (const c of s) {
    if (c==='\b') transcript=transcript.slice(0,-1);
    else if (c!=='\r') transcript+=c;
  }
  transcript=transcript.slice(-65536);
  $('log').textContent=transcript;
  $('log').scrollTop=$('log').scrollHeight;
}
function controls(){
  $('mode').textContent = !film.hidden ? '60 fps capture' : running ? 'Live ARM64' : 'Framebuffer';
  $('live').textContent = running ? 'Stop live' : 'Run live';
  $('live').disabled = !running && (!!pending || !transcript.endsWith('t0> '));
  $('replay').textContent = film.hidden ? 'Replay' : 'Stop';
}
function stop(){
  running=false;
  film.pause();
  film.hidden=true;
  controls();
}
function replay(){
  running=false;
  film.hidden=false;
  film.currentTime=0;
  controls();
  film.play().catch(stop);
}
film.onended=stop;
film.onerror=stop;
$('replay').onclick=()=>film.hidden?replay():stop();
$('live').onclick=()=>{
  if(running)return stop();
  stop();
  running=true;
  started=performance.now();
  pump();
};
function fault(message){
  stop();
  pending='failed';
  $('notice').textContent=message+' Reboot to restart the machine.';
  $('notice').hidden=false;
  $('state').textContent='Stopped';
  controls();
}
function pump(){
  if(pending)return;
  if(queue){
    pending='typing';
    worker.postMessage({keys:queue});
    queue='';
  }else if(running){
    const frame=Math.floor((performance.now()-started)*60/1000);
    if(frame>=960){stop();$('state').textContent='Ready';return}
    pending='drawing';
    worker.postMessage({keys:frame+' 1 0 &afterglow runFrames\r'});
  }
  $('state').textContent=pending?'Running':'Ready';
  controls();
}
worker.onerror=()=>fault('Could not load the ARM emulator.');
worker.onmessage=({data})=>{
  if(data.error)return fault(data.error);
  if(data.pixels)ctx.putImageData(new ImageData(new Uint8ClampedArray(data.pixels.buffer),180,360),0,0);
  // Suppress the echo of automatic frame requests, but keep any guest errors visible.
  if(pending!=='drawing' || !/^\d+ 1 0 &afterglow runFrames\r\nt0> $/.test(data.serial)){
    if(pending==='drawing')stop();
    receive(data.serial);
  }
  if(pending==='boot'){
    $('state').textContent='Compiling…';
    pending='compile';
    worker.postMessage({keys:'&afterglow compileTree 0 afterglow\r'});
    return;
  }
  pending='';
  pump();
};
function type(s){
  if(!s)return;
  stop();
  queue+=s;
  pump();
}
keys.addEventListener('keydown',e=>{
  if(e.ctrlKey||e.altKey||e.metaKey||e.isComposing)return;
  const s=e.key.length===1?e.key:{Backspace:'\b',Enter:'\r',Escape:'\x1b'}[e.key];
  if(s){e.preventDefault();type(s)}
});
keys.addEventListener('beforeinput',e=>{
  const s={deleteContentBackward:'\b',insertLineBreak:'\r',insertParagraph:'\r'}[e.inputType];
  if(s&&e.cancelable){e.preventDefault();type(s)}
});
keys.addEventListener('paste',e=>{
  e.preventDefault();type(e.clipboardData.getData('text/plain').replace(/\r?\n/g,'\r'));
});
keys.addEventListener('input',()=>{type(keys.value.replace(/\r?\n/g,'\r'));keys.value=''});
$('terminal').onclick=()=>{if(!getSelection()?.toString())focusKeys()};
$('monitor').onclick=focusKeys;
$('reset').onclick=()=>{if(confirm('Reboot T0 and clear memory?'))location.reload()};
$('help').onclick=()=>guide.showModal();
$('resume').onclick=()=>guide.close();
guide.onclose=focusKeys;
worker.postMessage({boot:true});
if(matchMedia('(prefers-reduced-motion: reduce)').matches)stop();
else replay();
if(matchMedia('(pointer:fine)').matches)focusKeys();
