// Minimal QEMU virt device subset for the same ARM image used by qemu-system-aarch64.
importScripts('unicorn.js');
const uart=0x09000000, fw=0x09020000, enc=new TextEncoder();
const tx=[], decoder=new TextDecoder();
const dir=new Uint8Array(68);
dir.set([0,0,0,1,0,0,0,28,0,32]);
dir.set(enc.encode('etc/ramfb'),12);
let cpu,uc,board,waiting,pc=0x40200000,cursor=0,fb,rx=[];
const read=(a,n)=>new DataView(cpu.mem_read(a,n).buffer);
function mmio(_,type,address,size,value){
  const a=Number(address), v=Number(value), write=type===uc.MEM_WRITE;
  if(a===fw+8&&write&&v===0x1900)cursor=0;
  if(a===fw&&!write)cpu.mem_write(a,Uint8Array.of(dir[cursor++]));
  if(a===fw+20&&write){
    const ptr=new DataView(new Uint32Array([v]).buffer).getUint32(0);
    const dma=read(ptr,16);
    if(dma.getUint32(0)!==0x200018||dma.getUint32(4)!==28)throw Error('Bad fw_cfg DMA');
    const config=read(dma.getUint32(12),28);
    if(config.getUint32(8)!==0x34325258||config.getUint32(16)!==180||
       config.getUint32(20)!==360||config.getUint32(24)!==720)throw Error('Bad ramfb configuration');
    fb=config.getUint32(4);
    cpu.mem_write(ptr,new Uint8Array(4));
  }
  if(a!==uart)return;
  if(write){
    if(tx.length<65536)tx.push(v&255);
  }else if(rx.length){
    cpu.mem_write(a,Uint8Array.of(rx.pop(),0,0,0));
  }else{
    // Re-enter the PL011 poll when the next key arrives.
    waiting=true;cpu.emu_stop();
  }
}
onmessage=async ({data})=>{
 try {
  if(data.boot){
    const [lib,layout,raw]=await Promise.all([MUnicorn(),fetch('board.json').then(r=>r.json()),fetch('turtles.bin').then(r=>r.arrayBuffer())]);
    uc=lib;board=layout;
    cpu=new uc.Unicorn(uc.ARCH_ARM64,uc.MODE_ARM);
    for(const [addr,mb] of [[0x40000000,16],[0x41000000,48],[0x47000000,3],[0x48000000,32]])cpu.mem_map(addr,mb<<20,uc.PROT_ALL);
    cpu.mem_map(uart,0x21000,uc.PROT_ALL);
    cpu.mem_write(pc,new Uint8Array(raw));
    cpu.hook_add(uc.HOOK_MEM_READ|uc.HOOK_MEM_WRITE,mmio,null,uart,fw+0xfff);
  }
  if(data.keys)rx=Array.from(enc.encode(data.keys)).reverse();
  if(data.stop){pc=board.recover;rx=[]}
  // Break at the RET after show has copied the entire frame. Resume
  // at the return address only when the page has presented these pixels.
  waiting=false;
  cpu.emu_start(pc,board.present,0,0);
  pc=waiting?board.poll:Number(cpu.reg_read_i64(uc.ARM64_REG_X30));
  const serial=decoder.decode(Uint8Array.from(tx));tx.length=0;
  if(waiting){
    postMessage({serial,waiting});
    return;
  }
  if(!fb)throw Error('No framebuffer configured');
  const pixels=cpu.mem_read(fb,180*360*4);
  for(let i=0;i<pixels.length;i+=4){
    const b=pixels[i];pixels[i]=pixels[i+2];pixels[i+2]=b;pixels[i+3]=255;
  }
  postMessage({serial,pixels,waiting},[pixels.buffer]);
 }catch(e){postMessage({error:String(e).slice(0,200)})}
};
