"""Pack a local test footer with AOSP avbtool. No device access or key installation."""
from pathlib import Path
from tempfile import TemporaryDirectory
from hashlib import sha256
import subprocess,sys
tool=Path('../../work/os/external/avb/avbtool.py' if sys.platform=='linux' else '../n17-tools/avbtool.py').resolve()
assert sha256(tool.read_bytes()).hexdigest()=='e5a664a38db623da00f080219bc0ee60a640a9dc4a872803616fae4938ac749b'
def run(*args):
    subprocess.run(args,check=True,timeout=40)
out=Path('out')
name=sys.argv[1] if sys.argv[1:] in (['usb-reset'],['usb-page'],['usb-page2'],['free-page'],['receive'],['receive2'],['ep0'],['ep0b'],['ep0c'],['ep0d'],['link'],['longlink'],['prompt'],['wifi-dt'],['wifi-clock'],['wifi-hold'],['wifi-perst'],['wifi-pmu'],['wifi-stage'],['wifi-root'],['wifi-route'],['wifi-fault'],['wifi-low'],['claim'],['ordered'],['rearm'],['idle'],['persist'],['timed'],['measure'],['lean'],['console'],['wifi-rings'],['wifi-start'],['wifi-ca7'],['wifi-vars'],['wifi-local'],['wifi-settled'],['wifi-receipt'],['wifi-sliced'],['wifi-whole'],['wifi-fast'],['wifi-piece'],['wifi-block'],['wifi-halt'],['wifi-wake'],['wifi-banks'],['wifi-desc'],['wifi-rom'],['wifi-board'],['wifi-cores'],['wifi-span'],['wifi-chip'],['wifi-bars'],['wifi-enum'],['wifi-lane'],['wifi-train'],['wifi-wl'],['wifi-rc'],['wifi-cal'],['wifi-pma'],['wifi-power'],['wifi-active'],['wifi-pads'],['wifi-parents'],['wifi-hub'],['wifi-mode'],['wifi-live'],['ip-usb']) else 'first-light'
compact=(out/'boot.img').read_bytes()
assert compact[4096:4096+len((out/'Image').read_bytes())]==(out/'Image').read_bytes()
with TemporaryDirectory() as tmp:
    key=Path(tmp)/'test.pem'
    pub=out/(name+'-public.pem')
    img=Path(tmp)/'boot.img'
    img.write_bytes(compact)
    run('openssl','genrsa','-out',key,'2048')
    run('openssl','pkey','-in',key,'-pubout','-out',pub)
    run(sys.executable,'-I',tool,'add_hash_footer','--image',img,'--partition_name','boot',
        '--partition_size','67108864','--algorithm','SHA256_RSA2048','--hash_algorithm','sha256','--key',key)
    run(sys.executable,'-I',tool,'verify_image','--image',img,'--key',pub)
    data=img.read_bytes()
    assert len(data)==67108864 and data.startswith(compact)
    with (out/(name+'.img')).open('xb') as f:
        f.write(data)
    print(sha256(data).hexdigest())
