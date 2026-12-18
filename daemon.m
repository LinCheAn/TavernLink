#import <Foundation/Foundation.h>
#import <Security/Security.h>
#include <sys/socket.h>
#include <sys/un.h>
#include <sys/stat.h>
#include <sys/wait.h>
#include <spawn.h>
#include <unistd.h>
#ifndef TESTING
#define SOCKET_PATH "/var/run/local.tavernlink.sock"
#define SCRIPT "/Library/PrivilegedHelperTools/local.tavernlink.service/pulse.pl"
#endif
static uid_t owner;
static BOOL trusted(int fd, SecRequirementRef req) {
    uid_t uid; gid_t gid;
    audit_token_t token;
    socklen_t len=sizeof(token);
    if(getpeereid(fd,&uid,&gid) || uid!=owner ||
       getsockopt(fd,SOL_LOCAL,LOCAL_PEERTOKEN,&token,&len) || len!=sizeof(token)) return NO;
    NSDictionary *attrs=@{(__bridge NSString*)kSecGuestAttributeAudit:[NSData dataWithBytes:&token length:len]};
    SecCodeRef code=NULL;
    if(SecCodeCopyGuestWithAttributes(NULL,(__bridge CFDictionaryRef)attrs,kSecCSDefaultFlags,&code)) return NO;
    OSStatus result=SecCodeCheckValidity(code,kSecCSDefaultFlags,req);
    CFRelease(code);
    return result==errSecSuccess;
}
int main(int argc, char **argv) {
    if(argc!=2 || !argv[1][0] || strlen(argv[1])>9 ||
       strspn(argv[1],"0123456789")!=strlen(argv[1])) return 1;
    owner=(uid_t)strtoul(argv[1],NULL,10);
    if(owner<501) return 1;
#ifndef TESTING
    if(geteuid()!=0) return 1;
#endif
    SecRequirementRef req=NULL;
    if(SecRequirementCreateWithString(CFSTR("cdhash H\"" CLIENT_HASH "\""),0,&req)) return 2;
    int server=socket(AF_UNIX,SOCK_STREAM,0);
    struct sockaddr_un addr={.sun_len=sizeof(addr),.sun_family=AF_UNIX,.sun_path=SOCKET_PATH};
    umask(0077);
    unlink(SOCKET_PATH);
    if(server<0 || bind(server,(void*)&addr,sizeof(addr)) || chown(SOCKET_PATH,owner,-1) ||
       chmod(SOCKET_PATH,0600) || listen(server,4)) return 3;
    for(;;) @autoreleasepool {
        int fd=accept(server,NULL,NULL);
        if(fd<0) {if(errno==EINTR) continue;return 4;}
        if(!trusted(fd,req)){close(fd);continue;}
        posix_spawn_file_actions_t actions;
        posix_spawnattr_t attr;
        if(posix_spawn_file_actions_init(&actions) || posix_spawnattr_init(&attr) ||
           posix_spawnattr_setflags(&attr,POSIX_SPAWN_CLOEXEC_DEFAULT) ||
           posix_spawn_file_actions_adddup2(&actions,fd,0) ||
           posix_spawn_file_actions_adddup2(&actions,fd,1)) return 5;
        char *args[]={"/usr/bin/perl",SCRIPT,argv[1],NULL};
        char *env[]={"PATH=/usr/bin:/bin:/usr/sbin:/sbin","LC_ALL=C",NULL};
        pid_t child;
        int error=posix_spawn(&child,args[0],&actions,&attr,args,env);
        close(fd);
        posix_spawn_file_actions_destroy(&actions);
        posix_spawnattr_destroy(&attr);
        if(!error) while(waitpid(child,NULL,0)<0 && errno==EINTR){}
    }
}
