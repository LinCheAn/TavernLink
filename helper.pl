use strict;
use warnings;
use Time::HiRes qw(sleep clock_gettime CLOCK_MONOTONIC);
my ($uid)=@ARGV;
die unless $uid =~ /\A[1-9][0-9]{0,8}\z/;
$|=1;
my $anchor="com.apple/tavern-$uid-$$";
my $pf='/sbin/pfctl';
my ($token,$loaded);
sub cleanup {
    if ($loaded) {
        system($pf,'-a',$anchor,'-F','rules')==0 or return 0;
        $loaded=0;
    }
    if (defined $token) {
        system($pf,'-X',$token)==0 or return 0;
        undef $token;
    }
    return 1;
}
END { cleanup() }
$SIG{PIPE}='IGNORE';
$SIG{TERM}=$SIG{INT}=$SIG{HUP}=sub {die "stopped"};
sub target {
    my ($remote,@lines)=@_;
    my @found;
    for (@lines) {
        chomp;
        if (/^n((?:[0-9]{1,3}\.){3}[0-9]{1,3}):([0-9]{1,5})->((?:[0-9]{1,3}\.){3}[0-9]{1,3}):(1119|3724)$/ && "$3:$4" eq $remote) {
            push @found, "block return-rst out quick inet proto tcp from $1 port $2 to $3 port $4 flags any\n";
        }
    }
    return @found==1 ? $found[0] : undef;
}
my ($outcome,$hits,$elapsed);
sub now { return clock_gettime(CLOCK_MONOTONIC) }
sub record {
    my ($status)=@_;
    my $file='/Library/PrivilegedHelperTools/local.tavernlink.service/last-result';
    open(my $fh,'>',$file) or return;
    chmod 0644,$file;
    printf $fh "time=%d status=%s original=%s packets=%s duration=%.2f\n",time,$status,$outcome,$hits,$elapsed;
    close $fh;
}
sub pulse {
    my ($pid,$remote)=@_;
    my $exe=`/bin/ps -p $pid -o comm=`;
    chomp $exe;
    return "GAME" unless $exe eq '/Applications/Hearthstone/Hearthstone.app/Contents/MacOS/Hearthstone';
    my @lines=`/usr/sbin/lsof -nP -a -p $pid -u $uid -i4TCP -sTCP:ESTABLISHED -Fn`;
    my $rule=target($remote,@lines) or return "MATCH";
    my $rules=`/sbin/pfctl -sr 2>/dev/null`;
    return "ANCHOR" unless $rules =~ m{^anchor "com\.apple/\*"}m;
    my $result=`/sbin/pfctl -E 2>&1`;
    return "PF" unless $result =~ /Token\s*:\s*(\d+)/i;
    $token=$1;
    open(my $pipe,'|-',$pf,'-a',$anchor,'-f','-') or return "PF";
    $loaded=1;
    print $pipe $rule;
    close($pipe) or return "PF";
    my $start=now();
    my $deadline=$start+7;
    $outcome="present";
    while (now()<$deadline) {
        my $left=$deadline-now();
        sleep($left<0.45 ? $left : 0.45) if $left>0;
        last if now()>=$deadline;
        my @current=`/usr/sbin/lsof -nP -a -p $pid -u $uid -i4TCP -sTCP:ESTABLISHED -Fn`;
        if ($? != 0) { $outcome="unknown"; last }
        my $same=target($remote,@current);
        if (!defined($same) || $same ne $rule) { $outcome="gone_or_changed"; last }
    }
    my $stats=`/sbin/pfctl -a $anchor -vvsr 2>/dev/null`;
    $hits=$1 if $?==0 && $stats =~ /Packets:\s*(\d+)/i;
    $elapsed=now()-$start;
    return "OK";
}
print "READY\n" or exit;
my $last=0;
while (defined(my $line=<STDIN>)) {
    last unless $line =~ /^([1-9]\d{0,6}) ((?:\d{1,3}\.){3}\d{1,3}:(?:1119|3724))\n\z/;
    my ($pid,$remote)=($1,$2);
    ($outcome,$hits,$elapsed)=("unchecked","unknown",0);
    my $status=time-$last<5 ? "WAIT" : pulse($pid,$remote);
    $last=time;
    if (!cleanup()) { record("CLEAN"); print "CLEAN\n"; last }
    record($status) unless $status eq "WAIT";
    print "$status\n" or last;
}
