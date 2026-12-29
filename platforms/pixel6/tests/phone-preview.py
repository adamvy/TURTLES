"""Overlay the original digital track on a real silent camera take."""
from pathlib import Path
from statistics import median
from subprocess import check_output,run
from avmeter import visual
import json
p=Path('evidence/private-prismcache-phone.webm')
dst=Path('evidence/Afterglow-Pixel6-score-overlay.webm')
assert __debug__ and not dst.exists()
def streams(path):
    return json.loads(check_output(['ffprobe','-v','error','-show_streams','-of','json',path]))['streams']
source=streams(p)
assert len(source)==1 and source[0]['codec_type']=='video' and source[0]['r_frame_rate']=='30/1'
hits=visual(p)
start=round(median([x for x,y in hits])*.03)
assert all(y>.7 and abs(.03*x-start)<2 for x,y in hits)
print('First visual frame', start, 'source soundtrack is T0 render, room audio absent',flush=True)
run(['ffmpeg','-nostdin','-n','-loglevel','error','-i',p,'-i','out/tide.wav','-map','0:v','-map','1:a',
     '-vf',f'trim=start_frame={start}:end_frame={start+480},setpts=PTS-STARTPTS,crop=282:564:34:150',
     '-c:v','libvpx-vp9','-threads','6','-row-mt','1','-speed','4','-crf','18','-b:v','0',
     '-c:a','libopus','-b:a','160k','-metadata','title=Afterglow on Pixel 6 with the Glass Tide digital score overlaid',dst],check=True)
assert [s['codec_type'] for s in streams(dst)]==['video','audio']
assert check_output(['ffprobe','-v','error','-count_frames','-select_streams','v','-show_entries','stream=nb_read_frames','-of','csv=p=0',dst]).strip()==b'480'
