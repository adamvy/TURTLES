"""Pass only the public address of giraffe's associated AP to the passive scan."""
import re
import subprocess

def current_peer():
    data = subprocess.check_output(['iw', 'dev', 'wlp6s0', 'link'], stderr=subprocess.DEVNULL)
    result = re.match(rb'Connected to ([0-9a-fA-F:]{17}) ', data)
    if not result or not re.search(rb'(?m)^\s*freq: 5240(?:\.0+)?\s*$', data):
        raise RuntimeError('No matching active station on channel 48')
    peer = bytes.fromhex(result[1].replace(b':', b'').decode('ascii'))
    if len(peer)!=6 or peer[0]&1 or not any(peer):
        raise RuntimeError('Invalid station peer')
    return peer

if __name__=='__main__':
    current_peer()

def station_name(auth=None):
    """Read only line one until provisioning the verified station."""
    import os, stat
    path = os.path.expanduser('~/.local/share/turtles/wifi-credentials')
    fd = os.open(path, os.O_NOFOLLOW | os.O_RDONLY | os.O_NONBLOCK | os.O_CLOEXEC)
    try:
        s = os.fstat(fd)
        if not stat.S_ISREG(s.st_mode) or s.st_uid != os.getuid() or s.st_mode & 0o077:
            raise RuntimeError('Expected a user-only station profile')
        name = bytearray()
        while len(name)<=32:
            ch = os.read(fd, 1)
            if ch==b'\n' and name:
                if auth is None:
                    return bytes(name)
                if name != auth:
                    break
                password = os.read(fd, 67).removesuffix(b'\n')
                if 8 <= len(password) <= 63 and all(32 <= v <= 126 for v in password):
                    return password
                break
            if not ch or ch in (b'\r', b'\n', b'\0'):
                break
            name += ch
        raise RuntimeError('Invalid station name')
    finally:
        os.close(fd)

