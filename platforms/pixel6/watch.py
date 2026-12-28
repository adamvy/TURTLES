"""Observe only the lab PID in the Mac USB registry. No device opens."""
import plistlib, subprocess, time
def devices(rows):
    if isinstance(rows, dict): rows = [rows]
    for row in rows:
        if row.get('idVendor') == 4617 and row.get('idProduct') == 1:
            yield {key: row.get(key) for key in ('idVendor','idProduct','USB Product Name','USB Serial Number','USB Address','bConfigurationValue','IOClass','USB Device Open','kUSBCurrentConfiguration','USB User Approved','USBPortType','UsbExclusiveOwner')}
        yield from devices(row.get('IORegistryEntryChildren',[]))
def snapshot():
    return plistlib.loads(subprocess.check_output(['ioreg','-a','-p','IOUSB','-l'], timeout=2))
if __name__ == '__main__':
    start = time.monotonic()
    last = None
    while time.monotonic() - start < 76:
        found = list(devices(snapshot()))
        if found != last:
            print(round(time.monotonic()-start,3), found, flush=True)
            last = found
        time.sleep(0.025)
    print('end')
