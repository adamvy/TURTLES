"""Measure host ICMP activity only for the bounded direct station test."""
import ipaddress, json, os, subprocess

def interface():
    dev=json.loads(subprocess.check_output(['ip','-j','-4','addr','show','dev','wlp6s0']))[0]
    v=[i for i in dev['addr_info'] if i['scope']=='global']
    if len(v)!=1 or v[0]['prefixlen']!=24:
        raise ValueError('Unexpected lab interface')
    return ipaddress.IPv4Address(v[0]['local'])

def counts():
    with open('/proc/net/snmp') as f:
        labels,data=(line.split()[1:] for line in f if line.startswith('Icmp:'))
    stats=dict(zip(labels,map(int,data)))
    return stats['InEchos'],stats['OutEchoReps']

def start(local):
    host=interface()
    before=counts()
    def end():
        x,y=counts()
        rows=json.loads(subprocess.check_output(['ip','-j','-4','neigh','show','dev','wlp6s0']))
        source=':'.join('%02x'%v for v in local)
        subnet=ipaddress.ip_network((host,24),strict=False)
        associated=any(i.get('lladdr')==source and ipaddress.IPv4Address(i['dst']) in subnet
                       and any(s in ('STALE','REACHABLE','DELAY','PROBE') for s in i['state']) for i in rows if ':' not in i['dst'])
        return associated,x-before[0],y-before[1]
    return host.packed+os.urandom(4)+bytes(3),end
