"""Read-only identification before RAM boot and after recovery."""
from pathlib import Path
import subprocess,sys,errno,os,re
tools=Path('../../platform-tools').resolve()
serial=os.environ.get('TURTLES_PIXEL_SERIAL','')
if not re.fullmatch('[A-Z0-9]+',serial):
    raise SystemExit('Set TURTLES_PIXEL_SERIAL to the dedicated development phone serial')
def august():
    assert __debug__
    subprocess.run([sys.executable,'check-stock.py','_b'],cwd=tools.parent/'recovery',check=True,timeout=55)
def android():
    assert __debug__
    def adb(*a):
        return subprocess.check_output([tools/'adb','-s',serial,*a],text=True,timeout=7).strip()
    assert adb('get-state')=='device'
    stock=dict(x.split('=',1) for x in Path('../../pixel.log').read_text().splitlines())
    assert stock['ro.product.device']=='oriole' and stock['ro.boot.slot_suffix']=='_a'
    assert stock['ro.build.fingerprint']=='google/oriole/oriole:16/BP2A.250605.031.A2/13578606:user/release-keys'
    stock.update({'ro.boot.flash.locked':'0','ro.boot.verifiedbootstate':'orange',
                  'gsm.version.baseband':'g5123b-145971-250328-B-13284995'})
    for k,want in stock.items():
        got=adb('shell','getprop',k)
        assert got==want,(k,got)
        print(k,got)
    print('Android verified')
if __name__=='__main__': august() if sys.argv[1:]==['--august'] else android()

def registry():
    for vendor in Path('/sys/bus/usb/devices').glob('*/idVendor'):
        device=vendor.parent
        def field(name): return (device/name).read_text().strip()
        try:
            if field('idVendor')!='1209' or field('idProduct')!='0001': continue
            yield {'USB Product Name':field('product'),'USB Serial Number':field('serial'),
                   'USB Address':int(field('devnum')),'bus':int(field('busnum')),
                   'kUSBCurrentConfiguration':int(field('bConfigurationValue') or 0),
                   'UsbExclusiveOwner':any(device.glob('*:1.0/driver'))}
        except OSError as exc:
            if exc.errno not in (errno.ENOENT,errno.ENODEV): raise
