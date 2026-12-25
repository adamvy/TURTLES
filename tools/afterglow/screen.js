const $ = id => document.getElementById(id);
const script = $('script'), code = $('code'), keys = $('keys'), guide = $('guide');
const ctx = $('display').getContext('2d');
const descriptions = {
  Orbit:'Draw a ringed planet with circles and lines.',
  Threads:'Build a curve out of straight lines.',
  Bounce:'Animate a trail with 120 calls to show.',
  Scratch:'Define a word, then try it in the console.',
  Blank:'Start with an empty T0 program.',
  Afterglow:'Advanced · 960 frames in order. Allow several minutes.'
};
const mobile = matchMedia('(max-width:750px)');
let examples, drafts = {}, current;
function position(){
  const before = code.value.slice(0,code.selectionStart);
  $('position').textContent = 'Ln '+before.split('\n').length+'   Col '+(before.length-before.lastIndexOf('\n'));
}
function scrollCode(){
  $('highlight').scrollTop = $('lines').scrollTop = code.scrollTop;
  $('highlight').scrollLeft = code.scrollLeft;
}
function highlight(){
  const value = drafts[current] = code.value;
  const changed = examples[current] !== value;
  $('restore').disabled = !changed;
  $('modified').textContent = changed?'Edited':'';
  $('lines').textContent = value.split('\n').map((_,i)=>i+1).join('\n');
  const view = $('highlight');
  view.replaceChildren();
  const tokens = /\/\/[^\n]*|\s+|\S+/g;
  for(const [token] of value.matchAll(tokens)){
    let kind;
    if(token.startsWith('//'))kind='comment';
    else if(/^-?\d+$/.test(token))kind='number';
    else if(/^(cls|show|rect|pset|point|line|disc|rgb|print|runFrames|compileTree)$/.test(token))kind='word';
    else if(/^(for|if|while|ifelse|let|[{}|\[\]])$|^[:&]/.test(token))kind='syntax';
    if(kind){
      const span=document.createElement('span');
      span.className=kind;
      span.textContent=token;
      view.append(span);
    }else view.append(token);
  }
  view.append('\n');
  position();
  scrollCode();
}
function load(){
  current=script.value;
  $('description').textContent=descriptions[current];
  $('file').textContent=current+'.t0';
  code.value=drafts[current]??examples[current];
  code.setSelectionRange(0,0);
  code.scrollTop=code.scrollLeft=0;
  highlight();
  controls();
}
script.onchange=load;
code.oninput=()=>{highlight();controls()};
code.onscroll=scrollCode;
code.onselect=code.onkeyup=code.onclick=position;
$('restore').onclick=()=>{
  if(confirm('Discard your edits to '+current+'?')){delete drafts[current];load()}
};
$('save').onclick=()=>{
  const a=document.createElement('a');
  a.href=URL.createObjectURL(new Blob([code.value],{type:'text/plain'}));
  a.download=current+'.t0';
  a.click();
  setTimeout(()=>URL.revokeObjectURL(a.href),1000);
};
$('edit').onclick=()=>{
  $('editor').scrollIntoView({block:'start'});
  code.focus({preventScroll:true});
};

let worker, phase, queue, transcript, frames, stopping;
function receive(s){
  if(!s)return;
  for(const c of s){
    if(c==='\b')transcript=transcript.slice(0,-1);
    else if(c!=='\r')transcript+=c;
  }
  transcript=transcript.slice(-65536);
  $('log').textContent=transcript;
  $('log').scrollTop=$('log').scrollHeight;
}
function notice(text){
  $('notice').textContent=text;
  $('notice').hidden=!text;
}
function controls(){
  const active=phase==='script'||phase==='display';
  $('run').hidden=active;
  $('run').disabled=phase!=='ready'||!code.value.trim()||!!queue;
  $('stop').hidden=!active;
  $('stop').disabled=stopping;
  $('state').textContent=stopping?'Stopping…':{
    boot:'Booting ARM64…', ready:'Ready', input:'Reading…', script:'Running…',
    display:'Running…', failed:'Stopped'
  }[phase];
}
function fault(message){
  phase='failed';stopping=false;
  notice(message+' Reboot to restart the machine.');
  controls();
}
function boot(){
  worker?.terminate();
  const vm=worker=new Worker('arm.js');
  phase='boot';transcript=queue='';frames=0;stopping=false;
  ctx.clearRect(0,0,180,360);
  $('log').textContent=$('frames').textContent='';
  notice('');controls();
  vm.onerror=()=>fault('Could not load the ARM emulator.');
  vm.onmessage=({data})=>{
    if(vm!==worker)return;
    if(data.error)return fault(data.error);
    receive(data.serial);
    if(data.waiting){
      phase='ready';stopping=false;
      controls();
      pump();
      return;
    }
    if(phase==='input')phase='display';
    // Keep at most one frame in flight. No timer advances the guest.
    requestAnimationFrame(()=>{
      if(vm!==worker)return;
      ctx.putImageData(new ImageData(new Uint8ClampedArray(data.pixels.buffer),180,360),0,0);
      if(phase!=='boot')$('frames').textContent='Frame '+(++frames);
      controls();
      vm.postMessage({stop:stopping});
    });
  };
  vm.postMessage({boot:true});
}
function pump(){
  if(!queue||phase!=='ready')return;
  phase='input';frames=0;
  worker.postMessage({keys:queue});
  queue='';
}
function type(s){
  if(!s||!['ready','input','boot'].includes(phase))return;
  queue+=s;
  pump();
}
function run(){
  if(phase!=='ready'||!code.value.trim())return;
  const prompt=transcript.match(/(?:^|\n)(t0|js|som)> $/);
  if(!prompt){
    notice('Finish the current console line first. Use :end or :cancel to leave paste mode.');
    $('log').scrollIntoView({block:'nearest'});
    keys.focus({preventScroll:true});
    return;
  }
  const source=code.value.trimEnd();
  if(/^:(end|cancel)$/m.test(source)||new TextEncoder().encode(source).length>65534){
    notice('The editor accepts up to 65,534 bytes. Reserve :end and :cancel for console input.');
    return;
  }
  phase='script';frames=0;
  $('frames').textContent='';
  controls();notice('');
  if(mobile.matches)$('monitor').scrollIntoView({block:'start'});
  worker.postMessage({keys:(prompt[1]==='t0'?'':':t0\r')+':paste\r'+source.replaceAll('\n','\r')+'\r:end\r'});
}
$('run').onclick=run;
$('stop').onclick=()=>{stopping=true;controls()};
code.onkeydown=e=>{
  if(e.key==='Enter'&&(e.ctrlKey||e.metaKey)){e.preventDefault();run()}
};
$('reset').onclick=()=>{
  if(confirm('Reboot ARM64? This clears VM memory and keeps your editor drafts.'))boot();
};
$('log').onclick=()=>{if(!getSelection()?.toString())keys.focus()};
keys.addEventListener('keydown',e=>{
  if(e.ctrlKey||e.altKey||e.metaKey||e.isComposing)return;
  const s=e.key.length===1?e.key:{Backspace:'\b',Enter:'\r',Escape:'\x1b'}[e.key];
  if(s){e.preventDefault();type(s)}
});
keys.addEventListener('beforeinput',e=>{
  const s={deleteContentBackward:'\b',insertLineBreak:'\r',insertParagraph:'\r'}[e.inputType];
  if(s&&e.cancelable){e.preventDefault();type(s)}
});
keys.onpaste=e=>{
  e.preventDefault();type(e.clipboardData.getData('text/plain').replace(/\r?\n/g,'\r'));
};
keys.oninput=()=>{type(keys.value.replace(/\r?\n/g,'\r'));keys.value=''};
$('help').onclick=()=>guide.showModal();
$('resume').onclick=()=>guide.close();
boot();
fetch('examples.json').then(r=>r.json()).then(data=>{
  examples={...data,Blank:''};
  script.disabled=code.disabled=$('save').disabled=false;
  load();
}).catch(()=>notice('Could not load the example scripts. Reload to retry.'));
if(matchMedia('(pointer:fine)').matches)keys.focus({preventScroll:true});
