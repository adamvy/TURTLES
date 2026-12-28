"""Bounded line transport only. No host evaluation of console input or output."""
import select,sys,time

def run(send,demo):
    plan=[('.free',None),('3 :labScale',''),('{ x | x labScale * } ::labTimes',''),
          ('4 :labScale',''),('14 labTimes print','42'),('labScale print','4'),
          ('2 meter',''),('37',''),('notDefinedYet','error unknown word'),
          ('5 + print','42'),('.free',None),('2 labTimes meter',''),
          ('{ x | x labTimes 1 + } ::labNext',''),('8 labNext print','25'),
          ('view','error unknown word'),('8 meter',''),('.free',None),(':quit','bye')]
    end=time.monotonic()+55
    print('T0 USB · 18 lines · 52 ASCII bytes each · 55 s · 20 s idle')
    print('Example: { x | x 2 * } ::labDouble   then   21 labDouble print')
    print('0..8 meter   .free   :quit')
    free=[]
    for seq in range(3,21):
        while True:
            remaining=min(20,end-time.monotonic())
            print(f'[{21-seq}] t0> ',end='',flush=True)
            if demo:
                line,expected=plan[seq-3]
                print(line,flush=True)
            elif remaining<=0 or not select.select([sys.stdin],[],[],remaining)[0]:
                line=':quit'
            else:
                raw=sys.stdin.readline()
                line=' '.join(raw.split()) if raw else ':quit'
                if not line:continue
            if line.isascii() and line.isprintable() and len(line)<=52:break
            print('Use at most 52 printable ASCII bytes.')
        begin=time.monotonic()
        status,data=send(seq,b'' if line==':quit' else line.encode('ascii'))
        assert data.endswith(b't0> ')
        text=data[:-4].removesuffix(b'\n').decode('ascii')
        assert all(32<=ord(ch)<=126 for ch in text)
        print(f'{text}  [{status}, {(time.monotonic()-begin)*1000:.1f} ms]',flush=True)
        if line=='.free' and not status:free.append(int(text))
        if demo:
            assert (text==expected if expected is not None else text.isdigit())
            assert status==(1 if text.startswith('error') else 0)
            time.sleep(2 if 'meter' in line else .35)
        if line==':quit' or status==5:break
    if free:print('Arena samples (bytes)',free)
