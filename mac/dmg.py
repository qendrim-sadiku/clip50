#!/usr/bin/python3
"""Makes the Mac installer from the zipped app without a Mac: a disk that shows Clip50 next to
Applications, so that it can be dragged there. Three steps, the middle one with libarchive's tar:
  mac/dmg.py files Clip50-VERSION-mac.zip disk.tar
  bsdtar -cf disk.iso --format iso9660 --options "!joliet,rockridge=strict,volume-id=Clip50" @disk.tar
  mac/dmg.py wrap disk.iso Clip50-VERSION.dmg"""
import io, plistlib, struct, sys, tarfile, zipfile, zlib

def files(source, target):
    with zipfile.ZipFile(source) as z, tarfile.open(target, 'w', format=tarfile.USTAR_FORMAT) as t:
        def add(name, kind, mode, data=b'', link=''):
            i = tarfile.TarInfo(name); i.type, i.mode, i.size, i.linkname, i.mtime = kind, mode, len(data), link, 1798588800
            t.addfile(i, io.BytesIO(data))
        add('Applications', tarfile.SYMTYPE, 0o755, link='/Applications')
        for f in z.infolist():
            folder = f.filename.endswith('/')
            add(f.filename.rstrip('/'), tarfile.DIRTYPE if folder else tarfile.REGTYPE, f.external_attr >> 16 & 0o777, b'' if folder else z.read(f))

def checksum(crc): return struct.pack('>II', 2, 32) + struct.pack('>I', crc) + bytes(124)

def wrap(source, target):
    """Apple's compressed disk image: packed pieces, a list of where they go, and a closing block."""
    disk = open(source, 'rb').read(); disk += bytes(-len(disk) % 512); sectors = len(disk) // 512
    data, pieces, step = b'', b'', 512
    for at in range(0, sectors, step):
        part = disk[at * 512:(at + step) * 512]; packed = zlib.compress(part, 9)
        kind, packed = (0x80000005, packed) if len(packed) < len(part) else (1, part)
        pieces += struct.pack('>IIQQQQ', kind, 0, at, len(part) // 512, len(data), len(packed)); data += packed
    pieces += struct.pack('>IIQQQQ', 0xffffffff, 0, sectors, 0, len(data), 0)
    whole = zlib.crc32(disk)
    table = b'mish' + struct.pack('>IQQQII', 1, 0, sectors, 0, step + 8, 0) + bytes(24) + checksum(whole)
    table += struct.pack('>I', len(pieces) // 40) + pieces
    title = 'whole disk (unknown partition : 0)'
    xml = plistlib.dumps({'resource-fork': {
        'blkx': [{'Attributes': '0x0050', 'CFName': title, 'Data': table, 'ID': '0', 'Name': title}],
        'plst': [{'Attributes': '0x0050', 'Data': bytes(1032), 'ID': '0', 'Name': ''}]}})
    end = b'koly' + struct.pack('>IIIQQQQQII', 4, 512, 1, 0, 0, len(data), 0, 0, 1, 1) + struct.pack('>QQ', whole, len(data))
    end += checksum(zlib.crc32(data)) + struct.pack('>QQ', len(data), len(xml)) + bytes(120)
    end += checksum(zlib.crc32(struct.pack('>I', whole))) + struct.pack('>IQ', 1, sectors) + bytes(12)
    assert len(end) == 512
    open(target, 'wb').write(data + xml + end)

{'files': files, 'wrap': wrap}[sys.argv[1]](sys.argv[2], sys.argv[3])
