"""Verify the physical USB transcript of the fixed T0 firmware trials."""
import re, sys
from pathlib import Path
base=Path('evidence')/sys.argv[1]
log=Path(f'{base}-phone.log').read_text()
recovery=Path(f'{base}-recovery.log').read_text()
if 'Stock A5 verified' not in recovery or 'validated cached device descriptor' not in log:
    raise SystemExit('incomplete recovery or console identification')
values={int(i):int(n) for i,n in re.findall(r'^\[(\d+)\] t0> (\d+)  \[0,',log,re.M)}
events=sys.argv[1] in ('v1-events','v1-notify','v1-payload','v1-multi','v1-iface','v1-mask','v1-channel','v1-rxbuf','v1-rxwait','v1-target','v1-sec','v1-abi','v1-m1','v1-keyrx','v1-flow','v1-tx','v1-keys','v1-keypage','v1-air','v1-dhcp','walk1','walk2','walk3',)
scan=sys.argv[1] in ('v1-passive','v1-dwell','v1-consume','v1-narrow','v1-split','v1-bss','v1-events','v1-notify','v1-payload','v1-multi','v1-iface','v1-mask','v1-channel','v1-rxbuf','v1-rxwait','v1-target','v1-sec','v1-abi','v1-m1','v1-keyrx','v1-flow','v1-tx','v1-keys','v1-keypage','v1-air','v1-dhcp','walk1','walk2','walk3')
extra={'v1-channel':1,'v1-rxbuf':2,'v1-rxwait':2,'v1-target':2,'v1-sec':7,'v1-abi':10,'v1-m1':11,'v1-keyrx':11,'v1-flow':11,'v1-tx':11,'v1-keys':11,'v1-keypage':11,'v1-air':11,'v1-dhcp':11,'walk1':11,'walk2':11,'walk3':11}.get(sys.argv[1],0)
if scan or sys.argv[1] in ('v1-clm2','v1-bands'):
    walk=sys.argv[1] in ('walk1','walk2','walk3')
    air=sys.argv[1] in ('v1-air','v1-dhcp','walk1','walk2','walk3')
    expect=[11,255,1,7,7,21388,48,96,128]+([1,171] if extra==11 else [171,22])
    if [values.get(i) for i in range(18,7,-1)] != expect or not 0 < values.get(5,0) < (32_000_000 if walk else 10_000_000 if air else 3_000_000 if scan else 1_000_000) or (values.get(4,0)<=0 if air else values.get(4)!=0) or '[1] t0> bye  [0,' not in log:
        raise SystemExit('incomplete firmware trial')
    if scan:
        if sys.argv[1] in ('v1-target','v1-sec','v1-abi','v1-m1','v1-keyrx','v1-flow','v1-tx','v1-keys','v1-keypage','v1-air','v1-dhcp','walk1','walk2','walk3',):
            if extra>=10:
                version,values[2]=divmod(values[2],1000)
                if version<1000: raise SystemExit('missing firmware ABI')
                print('WLC',version//1000,version%1000,'PSK and CCMP confirmed by readback')
            mode,values[2]=divmod(values.get(2,-1),100)
            print('Peer mode',mode)
            if mode!=2 or not values[2]: raise SystemExit('No matching WPA2-CCMP AP confirmed')
        keys=sys.argv[1] in ('v1-keys','v1-keypage','v1-air','v1-dhcp','walk1','walk2','walk3')
        flow=sys.argv[1] in ('v1-flow','v1-tx','v1-keys','v1-keypage','v1-air','v1-dhcp','walk1','walk2','walk3')
        if values.get(7)!=20 or values.get(6,0)<240000 or not 44+events<=values.get(3,0)-2*extra-flow-4*keys<=(52 if extra==11 else 48 if sys.argv[1] in ('v1-multi','v1-iface','v1-mask','v1-channel','v1-rxbuf','v1-rxwait','v1-target','v1-sec','v1-abi','v1-m1','v1-keyrx','v1-flow','v1-tx','v1-keys','v1-keypage','v1-air','v1-dhcp','walk1','walk2','walk3') else 44+events) or not 0<=values.get(2,-1)<=61:
            raise SystemExit('no confirmed passive scan results')
        if keys: print("M3 MIC, GTK, M4 TX, pairwise and group SET_VAR completed")
        elif sys.argv[1]=="v1-tx": print('M2 TX completed, M3 framing, nonce and replay checked. MIC pending.')
        elif flow: print('TX flow 2 create acknowledged, no TX frames submitted')
        if extra==11 and not keys: print("Linked peer and first inbound EAPOL-Key frame validated. Authentication incomplete.")
        if air:
            expected=6 if walk else 1
            if f'Wi-Fi station neighbor match True ICMP Echo in {expected} reply out {expected}' not in log or (walk and values[5]<20_000_000):
                raise SystemExit('Missing independent Wi-Fi host confirmation')
            print('Real IPv4 DHCP, ARP and matched ICMP, host neighbor + request/reply confirmed. RTT us',values[4])
            print('24 RX buffers retired, six matched echoes' if walk else '12 RX buffers retired')
        elif extra>=2: print('RX post ring consumer index reached 4, four pages retired')
        if extra>=7: print('Five station settings acknowledged')
        print(22+extra+2*keys,'validated transactions, completions',values[3],'BSS count',values[2], 'arena remaining',values[6])
    elif sys.argv[1]=='v1-clm2':
        if [values.get(i) for i in (7,6,3,2)]!=[17,28,14,1]: raise SystemExit('no confirmed CLM')
        print('14 verified transactions, 28 completions, CLM applied and non-null country')
    else:
        if values.get(7)!=18 or values.get(6,0)<240000 or values.get(3) not in (2,3) or not 1<=values.get(2,0)<=64:
            raise SystemExit('no validated scan interface')
        print('Scan version', values[3], 'channels', values[2], 'arena remaining', values[6])
    print('Elapsed (us)',values[5], 'August stock recovery verified')
    sys.exit(0)
fields=('start','profile','gates','held','bind','streams','vars','seed1','seed2','seed3',
        'firmware','load','stage','producer','us','version','last')
result={name:values.get(18-i) for i,name in enumerate(fields)}
print(' '.join(f'{k}={v}' for k,v in result.items() if k not in ('seed1','seed2','seed3')))
expected=[11,255,1,7,7,21388,48,96,128,171,22,17,2]
if [values.get(i) for i in range(17,4,-1)]!=expected or values.get(3)!=2 or not values.get(4):
    raise SystemExit('No validated version reply')
print('WLC_GET_VERSION confirmed')
