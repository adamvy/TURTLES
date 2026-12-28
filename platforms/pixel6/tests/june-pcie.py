"""Report selected call sites from the exact June GPL PCIe module. No module execution."""
import zipfile,hashlib,struct,pathlib
z=zipfile.ZipFile(next(pathlib.Path('..').glob('oriole-bp2a*factory*.zip')))
with z.open(next(n for n in z.namelist() if '/image-' in n and n.endswith('.zip'))) as f:
    d=zipfile.ZipFile(f).read('vendor_dlkm.img')
assert d[1080:1082]==bytes.fromhex('53ef')
p=-1
while True:
    p=d.find(b'\x7fELF',p+1)
    if p<0: raise ValueError("June module hash not found")
    if d[p+4:p+6]!=b'\x02\x01':continue
    o=struct.unpack_from('<Q',d,p+40)[0]
    n=struct.unpack_from('<H',d,p+60)[0]
    if o+n*64>len(d)-p:continue
    b=d[p:p+o+n*64]
    if hashlib.sha256(b).hexdigest()=='162c73dfdfe823785619d6adb37d154a3e42dc39005c624bc8b8ef07b9d041fb':
        print('matched exact GPL module',len(b))
        break
sections=[struct.unpack_from('<IIQQQQIIQQ',b,o+i*64) for i in range(n)]
def data(sec):return b[sec[4]:sec[4]+sec[5]]
for sec in sections:
    if sec[1]!=4:continue
    sym=sections[sec[6]]
    names=data(sections[sym[6]])
    symbols=[(names[k:].split(b'\0')[0].decode(),j,a,l,typ) for k,typ,_,j,a,l in struct.iter_unpack('<IBBHQQ',data(sym))]
    funcs=[x for x in symbols if x[1]==sec[7] and x[4]&15==2]
    for addr,info,add in struct.iter_unpack('<QQq',data(sec)):
        if info&0xffffffff not in (282,283): continue
        target=symbols[info>>32][0]
        if not any(w in target for w in ('pm_runtime','direction_output_raw','pinctrl_','s2mpu','priv_reg','gpio_request','regmap_update','clk_prepare','pinctrl_get','phy_init','resumed_phydown','gpio_direction','clk_enable','pcie_rc_poweron')):continue
        for name,j,a,l,typ in funcs:
            if a<=addr<a+l and name in ('exynos_pcie_rc_probe','exynos_pcie_rc_parse_dt','setup_s2mpu_mem','exynos_pcie_rc_get_pin_state','exynos_pcie_rc_resumed_phydown','s2mpu_update_refcnt'):
                print(name,hex(addr-a),target)
                if target=='gpiod_direction_output_raw':
                    assert struct.unpack_from('<I',data(sections[j]),addr-4)[0]==0x2a1f03e1
                    print('  raw low')
    for fn,j,a,l,typ in funcs:
        if fn=='exynos_pcie_rc_probe': offsets=range(0x580,0x668,4)
        elif fn=='exynos_pcie_rc_resumed_phydown': offsets=range(0x98,0xd0,4)
        else: continue
        for off in offsets:
            ins,=struct.unpack_from('<I',data(sections[j]),a+off)
            if ins>>26!=37:continue
            dest=a+off+((ins&0x3ffffff)^0x2000000)*4-0x8000000
            for name,_,base,_,_ in funcs:
                if base!=dest:continue
                print(fn,hex(off),name)
                if name=='writel':
                    value,addr=struct.unpack_from('<II',data(sections[j]),a+off-8)
                    assert value==0x2a1f03e0 and addr&0xffc003ff==0x91000101
                    print('  zero, relative offset',hex((addr>>10)&4095))
