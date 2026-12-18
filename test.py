import socket, uuid, os, subprocess, pathlib, tempfile
src=pathlib.Path(__file__).with_name("helper.pl").read_text()
with tempfile.TemporaryDirectory(dir="/private/tmp",prefix="td-") as tmp:
    path=pathlib.Path(tmp)
    link="/private/tmp/td-"+str(uuid.uuid4()).upper()
    os.symlink(tmp,link)
    try:
        s=socket.socket(socket.AF_UNIX)
        s.bind(link+"/link")
        s.listen()
        s.settimeout(4)
        for name,cmd in [('ps','echo /Applications/Hearthstone/Hearthstone.app/Contents/MacOS/Hearthstone'),('lsof','cat '+tmp+'/connections'),('pfctl','''echo "$@" >> '''+tmp+'''/calls
case "$1" in
-sr) echo 'anchor "com.apple/*" all';;
-E) echo "Token : 123" >&2;;
-a) if [ "$3" = "-f" ]; then cat >> '''+tmp+'''/calls; test ! -f '''+tmp+'''/fail; fi;;
esac''')]:
            f=path/name
            f.write_text('#!/bin/sh\n'+cmd+'\n')
            f.chmod(0o700)
            for prefix in ['/usr/sbin/','/sbin/','/bin/']:
                src=src.replace(prefix+name,str(f))
        assert '/sbin/pfctl' not in src
        p=subprocess.Popen(['/usr/bin/perl','-e',src,str(os.getuid()),link+'/link'])
        c,_=s.accept()
        c.settimeout(5)
        assert c.recv(64)==b'READY\n'
        line="n192.0.2.12:55555->192.0.2.25:3724\n"
        def send(n,expected):
            (path/'connections').write_text(line*n)
            c.sendall(b'1234 192.0.2.25:3724\n')
            result=c.recv(64)
            assert result==expected,result
        import time
        send(0,b'MATCH\n')
        send(1,b'WAIT\n')
        time.sleep(5)
        send(2,b'MATCH\n')
        assert not (path/'calls').exists()
        time.sleep(5)
        send(1,b'OK\n')
        time.sleep(5)
        (path/'fail').touch()
        send(1,b'PF\n')
        c.close()
        assert p.wait(timeout=3)==0
        log=(path/'calls').read_text()
        print(log)
        assert log.count('-F rules')==log.count('-X 123')==2
    finally:
        os.unlink(link)
