import subprocess,pathlib,tempfile,os,time
src=pathlib.Path('helper.pl').read_text()
with tempfile.TemporaryDirectory(dir='.') as tmp:
    p=pathlib.Path(tmp).resolve()
    src=src.replace('/Library/PrivilegedHelperTools/local.tavernlink.service/last-result',str(p/'last'))
    for name,cmd in [('ps','echo /Applications/Hearthstone/Hearthstone.app/Contents/MacOS/Hearthstone'),('lsof','''if test -f first; then cat next; else touch first; cat original; fi'''),('pfctl','''echo "$@" >> calls
case "$1" in
-sr) echo 'anchor "com.apple/*" all';;
-E) echo "Token : 123" >&2;;
-a) case "$3" in
-f) cat >> calls; test ! -f fail;;
-vvsr) echo '[ Evaluations: 3 Packets: 1 Bytes: 40 States: 0 ]';;
esac;;
esac''')]:
        f=p/name
        f.write_text('#!/bin/sh\n'+cmd+'\n')
        f.chmod(0o700)
        for prefix in ['/usr/sbin/','/sbin/','/bin/']:
            src=src.replace(prefix+name,str(f))
    assert '/sbin/pfctl' not in src and '/usr/sbin/lsof' not in src
    line='n192.0.2.12:55555->192.0.2.25:1119\n'
    for n,nxt,status in [(0,line,'MATCH'),(2,line,'MATCH'),(1,'','gone_or_changed'),(1,line.replace('55555','55556'),'gone_or_changed'),(1,line,'present'),(1,line,'PF')]:
        for f in ['first','last','calls']:(p/f).unlink(missing_ok=True)
        if status=='PF': (p/'fail').touch()
        (p/'original').write_text(line*n)
        (p/'next').write_text(nxt)
        t=time.monotonic()
        x=subprocess.run(['/usr/bin/perl','-e',src,'501'],input='1234 192.0.2.25:1119\n',text=True,capture_output=True,cwd=p,timeout=11,check=True)
        elapsed=time.monotonic()-t
        r=(p/'last').read_text()
        print(r.strip(),x.stdout.splitlines(),flush=True)
        assert status in r and '192.0' not in r
        if n!=1: assert not (p/'calls').exists()
        else:
            log=(p/'calls').read_text()
            assert log.count('-F rules')==log.count('-X 123')==1
            if status!='PF': assert 'packets=1' in r
            if status=='present':assert 7<=elapsed<9
            else:assert elapsed<2
