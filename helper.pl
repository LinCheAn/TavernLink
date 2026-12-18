use strict;
use warnings;
use IO::Socket::UNIX;
use IO::Select;
use Time::HiRes qw(sleep);
my ($uid,$path)=@ARGV;
die unless $uid =~ /^[1-9][0-9]*$/ && $path =~ m{^/private/tmp/td-[A-F0-9-]{36}/link$};
my $sock=IO::Socket::UNIX->new(Peer=>$path) or die "socket";
$sock->autoflush(1);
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
    sleep(1.8);
    return "OK";
}
print $sock "READY\n";
my $sel=IO::Select->new($sock);
my $last=0;
while ($sel->can_read(7200)) {
    my $line=<$sock> // last;
    last unless $line =~ /^([1-9]\d{0,6}) ((?:\d{1,3}\.){3}\d{1,3}:(?:1119|3724))\n\z/;
    my ($pid,$remote)=($1,$2);
    my $status=time-$last<5 ? "WAIT" : pulse($pid,$remote);
    $last=time;
    if (!cleanup()) { print $sock "CLEAN\n"; last }
    print $sock "$status\n" or last;
}
