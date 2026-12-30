#!/usr/bin/python3
"""Builds Clip50.app for Apple silicon and Intel on Linux, for when no Mac is at hand.
Run it as root in a throwaway container, because it puts stand-ins at /usr/bin/ld and
/usr/bin/codesign. Needs Blood, LLVM 18 with lld, and ImageMagick.
Usage: mac/cross.py OUTPUT_FOLDER"""
import hashlib, os, plistlib, re, struct, subprocess, sys, tempfile, zipfile

out = os.path.abspath(sys.argv[1]); os.makedirs(out, exist_ok=True)
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
work = tempfile.mkdtemp(); sdk = work + '/sdk'
package = open('package.blood').read()
version = re.search(r'version: "(.*?)"', package)[1]

# What the Blood runtime itself uses from macOS.
SYSTEM = '''
_CFRelease _OBJC_EHTYPE_id __NSGetEnviron __Unwind_Resume ___bzero ___error ___getdirentries64
___objc_personality_v0 __exit __tlv_atexit __tlv_bootstrap _atexit _bzero _calloc _clock_gettime
_clock_gettime_nsec_np _close _dlerror _dlsym _dprintf _dup2 _fchmod _fcntl _fflush _free _fstat
_fstat$INODE64 _fstatat _fstatat$INODE64 _fsync _getentropy _getenv _getpagesize _getpid _getppid
_issetugid _lstat _lstat$INODE64 _madvise _malloc _memchr _memcmp _memcpy _memmove _memset _mkdir
_mkdirat _mmap _mprotect _munmap _nanosleep _objc_begin_catch _objc_end_catch _objc_release _objc_retain
_open _openat _os_sync_wait_on_address _os_sync_wake_by_address_all _os_sync_wake_by_address_any _pipe
_posix_memalign _pread _pthread_atfork _pthread_is_threaded_np _pthread_key_create _pthread_main_np
_pthread_self _pthread_setspecific _putchar _raise _read _realloc _rename _renameat _rmdir _sched_yield
_sigaction _sigaltstack _sigprocmask _strlen _sysctl _umask _unlink _unlinkat _usleep _write'''.split()

def write_sdk():
    """Lists of the names in Apple's libraries, which is all the linker needs to know."""
    names = re.findall(r'"(\w+)"', package.split('// Mac\n')[1].split(']')[0])
    names = {'_' + n for n in names if not n.startswith('clip50_')} | set(SYSTEM)
    F = '/System/Library/Frameworks/%s.framework/'
    libs = {n: (F % n + n + '.tbd', F % n + 'Versions/%s/%s' % ('C' if n == 'AppKit' else 'A', n)) for n in
            ('AppKit', 'ApplicationServices', 'Carbon', 'CoreFoundation', 'CoreGraphics', 'CoreText', 'ImageIO', 'QuartzCore')}
    libs['objc'] = ('/usr/lib/libobjc.tbd', '/usr/lib/libobjc.A.dylib')
    libs['System'] = ('/usr/lib/libSystem.tbd', '/usr/lib/libSystem.B.dylib')
    owners = [(r'_CGImage(Source|Destination)', 'ImageIO'), ('_CG', 'CoreGraphics'), ('_CT', 'CoreText'),
              ('_CF', 'CoreFoundation'), ('_AX', 'ApplicationServices'), (r'_(GetApplicationEvent|InstallEvent|(Unr|R)egisterEvent)', 'Carbon'),
              (r'_+(objc_|OBJC_|sel_|class_)', 'objc'), ('', 'System')]
    has = {}
    for n in sorted(names): has.setdefault(next(o for p, o in owners if re.match(p, n)), []).append(n)
    both = '[ x86_64-macos, arm64-macos ]'
    for lib, (path, install) in libs.items():
        text = f"--- !tapi-tbd\ntbd-version: 4\ntargets: {both}\ninstall-name: '{install}'\n"
        if lib == 'AppKit':
            text += f"reexported-libraries:\n  - targets: {both}\n    libraries: [ '{libs['CoreFoundation'][1]}', '{libs['objc'][1]}' ]\n"
        if lib in has: text += f"exports:\n  - targets: {both}\n    symbols: [ {', '.join(has[lib])} ]\n"
        for p in (path, install.replace('.dylib', '') + '.tbd'):
            os.makedirs(os.path.dirname(sdk + p), exist_ok=True); open(sdk + p, 'w').write(text + '...\n')

def write_tools():
    """A Mac linker that understands this clang, and a codesign that leaves the signing to `sign`."""
    ld = '''#!/usr/bin/python3
import os, sys
a, out = sys.argv[1:], ['ld64.lld', '-fixup_chains']
while a:
    x = a.pop(0)
    if x in ('-macosx_version_min', '-macos_version_min'):
        v = a.pop(0); out += ['-platform_version', 'macos', v, v]
    else: out.append(x)
os.execv('/usr/lib/llvm-18/bin/ld64.lld', out)
'''
    for path, text in (('/usr/bin/ld', ld), ('/usr/bin/codesign', '#!/bin/sh\nexit 0\n')):
        if os.path.lexists(path): os.remove(path)
        open(path, 'w').write(text); os.chmod(path, 0o755)

def build():
    env = dict(os.environ, SDKROOT=sdk)
    runs = [subprocess.Popen(['blood', '--db', f'{work}/db-{a}', 'build', 'clip50.mac.main', '--target', f'macos-{a}', '-o', f'{work}/{a}'], env=env)
            for a in ('x64', 'arm64')]
    if any([r.wait() for r in runs]): sys.exit('the build failed')
    return [bytearray(open(f'{work}/{a}', 'rb').read()) for a in ('x64', 'arm64')]

def blob(magic, body): return struct.pack('>II', magic, len(body) + 8) + body

def sign(code, name, info, resources):
    """Signs one program without a developer account, like `codesign --sign -` does."""
    commands, size = struct.unpack_from('<II', code, 16)
    at, sig = 32, None
    for _ in range(commands):
        cmd, length = struct.unpack_from('<II', code, at)
        if cmd == 0x19 and code[at + 8:at + 24].rstrip(b'\0') == b'__TEXT': text = struct.unpack_from('<Q', code, at + 48)[0]
        if cmd == 0x19 and code[at + 8:at + 24].rstrip(b'\0') == b'__LINKEDIT': link = at
        if cmd == 0x1d: sig = at
        at += length
    if sig: del code[struct.unpack_from('<I', code, sig + 8)[0]:]
    else:
        assert not any(code[at:at + 16]), 'no room for the signature'
        sig = at; struct.pack_into('<II', code, 16, commands + 1, size + 16)
    code += bytes(-len(code) % 16); limit = len(code)
    pages, ident = (limit + 4095) // 4096, name.encode() + b'\0'
    rules = blob(0xfade0c01, struct.pack('>I', 0)); cms = blob(0xfade0b01, b'')
    hashes = 88 + len(ident) + 3 * 32
    directory = hashes + pages * 32
    total = 12 + 3 * 8 + directory + len(rules) + len(cms); room = total + -total % 16
    struct.pack_into('<IIII', code, sig, 0x1d, 16, limit, room)
    start = struct.unpack_from('<Q', code, link + 40)[0]; used = limit + room - start
    struct.pack_into('<Q', code, link + 32, used + -used % 16384)
    struct.pack_into('<Q', code, link + 48, used)
    sha = lambda b: hashlib.sha256(b).digest()
    cd = struct.pack('>IIIIIIIBBBBIIIIQQQQ', 0x20400, 2, hashes, 88, 3, pages, limit, 32, 2, 0, 12, 0, 0, 0, 0, 0, 0, text, 1)
    cd += ident + sha(resources) + sha(rules) + sha(info) + b''.join(sha(code[i:i + 4096]) for i in range(0, limit, 4096))
    cd = blob(0xfade0c02, cd); assert len(cd) == directory
    first = 12 + 3 * 8
    index = struct.pack('>IIIIIII', 3, 0, first, 2, first + len(cd), 0x10000, first + len(cd) + len(rules))
    whole = blob(0xfade0cc0, index + cd + rules + cms); assert len(whole) == total
    return bytes(code) + whole + bytes(room - total)

def icon():
    """An .icns file is a list of PNG pictures."""
    body = b''
    for kind, size in ((b'ic11', 32), (b'ic12', 64), (b'ic07', 128), (b'ic13', 256), (b'ic08', 256), (b'ic14', 512), (b'ic09', 512), (b'ic10', 1024)):
        png = subprocess.run(['convert', 'mac/clip50.png', '-resize', f'{size}x{size}', '-strip', 'png32:-'], check=True, stdout=subprocess.PIPE).stdout
        body += kind + struct.pack('>I', len(png) + 8) + png
    return b'icns' + struct.pack('>I', len(body) + 8) + body

def seal(files):
    """The list of everything in the app that must not change."""
    lang = {r'^Resources/.*\.lproj/': {'optional': True, 'weight': 1000.0}, r'^Resources/.*\.lproj/locversion.plist$': {'omit': True, 'weight': 1100.0},
            r'^Resources/Base\.lproj/': {'weight': 1010.0}}
    return plistlib.dumps({
        'files': {n: hashlib.sha1(b).digest() for n, b in files.items()},
        'files2': {n: {'hash2': hashlib.sha256(b).digest()} for n, b in files.items()},
        'rules': {'^Resources/': True, '^version.plist$': True, **lang},
        'rules2': {r'.*\.dSYM($|/)': {'weight': 11.0}, r'^(.*/)?\.DS_Store$': {'omit': True, 'weight': 2000.0},
                   r'^(Frameworks|SharedFrameworks|PlugIns|Plug-ins|XPCServices|Helpers|MacOS|Library/(Automator|Spotlight|LoginItems))/': {'nested': True, 'weight': 10.0},
                   '^.*': True, r'^Info\.plist$': {'omit': True, 'weight': 20.0}, '^PkgInfo$': {'omit': True, 'weight': 20.0},
                   '^Resources/': {'weight': 20.0}, '^[^/]+$': {'nested': True, 'weight': 10.0},
                   r'^embedded\.provisionprofile$': {'weight': 20.0}, r'^version\.plist$': {'weight': 20.0}, **lang}})

write_sdk(); write_tools()
programs = build()
info = open('mac/Info.plist').read().replace('VERSION', version).encode()
name = plistlib.loads(info)['CFBundleIdentifier']
pictures = {'Resources/clip50.icns': icon()}
resources = seal(pictures)
signed = [sign(p, name, info, resources) for p in programs]
# One file for both chips: a short table, then the two programs.
fat, at = struct.pack('>II', 0xcafebabe, 2), 16384
for p, (cpu, kind) in zip(signed, ((0x01000007, 3), (0x0100000c, 0))):
    fat += struct.pack('>IIIII', cpu, kind, at, len(p), 14); at += len(p) + -len(p) % 16384
for p in signed: fat += bytes(-len(fat) % 16384) + p
path = f'{out}/Clip50-{version}-mac.zip'
with zipfile.ZipFile(path, 'w', zipfile.ZIP_DEFLATED) as z:
    def add(n, data=b'', mode=0o100644):
        i = zipfile.ZipInfo('Clip50.app/' + n, (2026, 12, 30, 0, 0, 0)); i.create_system = 3
        i.external_attr = mode << 16 | (0x10 if n.endswith('/') or not n else 0); i.compress_type = zipfile.ZIP_DEFLATED
        z.writestr(i, data)
    for d in ('', 'Contents/', 'Contents/MacOS/', 'Contents/Resources/', 'Contents/_CodeSignature/'): add(d, mode=0o40755)
    add('Contents/Info.plist', info); add('Contents/MacOS/Clip50', fat, 0o100755)
    add('Contents/_CodeSignature/CodeResources', resources)
    for n, b in pictures.items(): add('Contents/' + n, b)
print(path, os.path.getsize(path), 'bytes')
