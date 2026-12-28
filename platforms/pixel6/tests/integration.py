"""Only the RFC and synthetic fixtures from tests/auth.py, never a profile."""
from contextlib import redirect_stdout
import io,runpy
with redirect_stdout(io.StringIO()):
    f=runpy.run_path('../../tests/auth.py')
def vec(name,data):
    print(len(data),'1 vector :'+name)
    for i,v in enumerate(data):
        if v: print(v,name,i,':@')
vec('testPMK',f['pmk'])
vec('testAP',f['peer'])
vec('testSTA',f['local'])
vec('testAN',bytes([4])*32)
vec('testSN',bytes([3])*32)
vec('testRSN',f['a'].RSN)
vec('testAnswer',f['answer'])
vec('testMIC',f['reply'][36:52])
header=f['peer']+f['local']+bytes.fromhex('888e')
vec('testTwo',header+f['wire'])
vec('testThree',f['local']+f['peer']+header[12:]+f['m3'])
vec('testFour',header+f['wire4'])
