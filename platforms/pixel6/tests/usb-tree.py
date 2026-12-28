"""Summarize static USB properties from local factory DTBs. No device access."""
from pathlib import Path
from hashlib import sha256
import subprocess
def get(node,*key,kind='s'):
    mode=['-t',kind] if key else ['-p']
    return subprocess.check_output(['fdtget',*mode,tree,node,*key],text=True).strip()
trees=sorted(Path('out').glob('stock*.dtb'))
assert trees
for tree in trees:
    print(tree,sha256(tree.read_bytes()).hexdigest())
    parent='/usb@11110000'
    child=parent+'/dwc3'
    region='/reserved-memory/xhci_dma@97000000'
    for node in ('/','/chosen',parent,child,region):
        print(node,' '.join(get(node).splitlines()))
    print('wrapper',get(parent,'compatible'),get(parent,'clock-names'))
    print('core',get(child,'compatible'),get(child,'dr_mode'))
    handle=get(child,'memory-region',kind='x')
    assert handle==get(region,'phandle',kind='x')
    print('pool',handle,get(region,'compatible'),get(region,'reg',kind='x'))
    assert 'no-map' in get(region).splitlines()
    assert not get(child,'direct-usb-access',kind='x')
    for node in ('/',parent,child):
        print(node,'DMA properties',sorted(set(get(node).splitlines()) &
              {'dma-ranges','dma-coherent','iommu-map','iommus','dma-noncoherent'}))
