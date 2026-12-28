"""Compare matched one-lane data and verify the generated T0 table."""
from pathlib import Path
import re,collections
root=Path(__file__).resolve().parents[3]
google=(root/'work/kernel/private/google-modules/soc/gs/drivers/pci/controller/dwc-whi/pcie-exynos-gs101-rc-cal.c').read_text().splitlines()
reference=(root/'audit/b-pcie-gs101-cal.c').read_text()
banks={'phy_base_regs':'PHY','phy_pcs_base_regs':'PCS','elbi_base_regs':'ELBI'}
# Manually checked val expressions in the pinned C. Exclude second lane.
rmw={65:(128,0),121:(128,128),294:(48,16),311:(24,16)}
for label,first,last in [('pwrdn',37,66),('pwrdn_clear',69,98),('config',115,322)]:
 a,b=[],[]
 for i in range(first,last+1):
  if 122<=i<=126 or i in [273,278,283,288] or 295<=i<=300:continue
  line=google[i-1].strip()
  if line.startswith('writel('):
   v,r,o=re.match(r'writel\((\w+), (\w+) \+ (\w+)\);',line).groups()
   a.append((banks[r],int(o,0),*(rmw[i] if v=='val' else [int(v,0)])))
  if line.startswith(('mdelay(','udelay(')):
   a.append(('delay',int(line.split('(')[1].split(')')[0])*(1000 if line[0]=='m' else 1)))
 for line in reference.split('gs101_pcie_phy_'+label+'_ops[] = {')[1].split('};')[0].splitlines():
  if not line.strip():continue
  x=line.split('(')[1].split(')')[0].split(', ')
  b.append(('delay',int(x[0])) if len(x)==1 else (x[0].split('_')[-1],*[int(n,0) for n in x[1:]]))
 print(label,len(a),len(b),collections.Counter(x[0] for x in a),a==b)
 assert a==b,[(i,x,y) for i,(x,y) in enumerate(zip(a,b)) if x!=y][:2]
 # Serialize only the verified one-lane table. No arbitrary target addresses.
 def encode(x):
  if x[0]=='delay':return (4096,x[1])
  bank,offset,*values=x
  if len(values)==2:
   return (4097+[('PHY',1024,128),('PCS',8,128),('PCS',8,48),('PHY',1488,24)].index((bank,offset,values[0])),values[1])
  base,limit,bias={'PHY':(0,8192,0),'PCS':(0,4096,2048),'ELBI':(5120,5132,3072)}[bank]
  assert base<=offset<limit and offset%4==0
  return ((offset-base)//4+bias,values[0])
 if label=='pwrdn':lines=['// Fixed channel 1. Word indices 0 PHY, 2048 PCS, 3072 reset trio.']
 lines.append('[')
 for j in range(0,len(a),8):lines.append('  '+'  '.join('%d %d'%encode(x) for x in a[j:j+8]))
 lines.append('] :'+{'pwrdn':'calDown','pwrdn_clear':'calClear','config':'calConfig'}[label])
assert __debug__
text='\n'.join(lines)+'\n'
path=Path(__file__).resolve().parents[1]/'wifi-table.t0'
if path.exists():assert path.read_text()==text
else:path.write_text(text)
