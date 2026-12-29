import array, math, struct, sys, wave
from pathlib import Path
d=Path("out")
arena=[]
with open(sys.argv[1],"rb") as stream, (d/"glow.bgr").open("wb") as frames, wave.open(str(d/"tide.wav"),"wb") as track:
    track.setparams((2,2,48000,0,"NONE",""))
    audio=array.array("h")
    for n in range(960):
        frame=stream.read(259200)
        data=stream.read(3200)
        size,tag,_,_=struct.unpack("<4I",stream.read(16))
        assert tag==n and size>0
        arena.append(size)
        frames.write(frame)
        track.writeframesraw(data)
        audio.frombytes(data)
    assert not stream.read(1)
assert len(audio)==1536000 and audio[::2]==audio[1::2]
peak=max(map(abs,audio))
rms=math.sqrt(sum(x*x for x in audio)/len(audio))
assert 500<peak<32000 and rms>100
print("960 frames / 768000 stereo sample frames, peak",peak,"RMS",round(rms,1),"arena/frame",min(arena),max(arena))
