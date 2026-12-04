#!/usr/bin/python3
"""Install a new system into the A/B slot that is not running.

usage: k11c-ab-update.py SYSTEM_IMG [--boot BOOT_IMG] [--no-keep] [--no-reboot]

SYSTEM_IMG and BOOT_IMG are local paths or http(s):// URLs (downloaded to
/userdata/k11c-ab/ first). Without --boot the running slot's boot partition is
copied, so the new rootfs must carry modules for the running kernel.

Steps: write the image to system_<other>, read it back and compare, fsck and
grow it, copy the claim token / WiFi / SSH keys from the running system unless
--no-keep, then give the new slot priority 15 and 7 tries in misc. The running
slot stays at priority 14 and successful, so U-Boot falls back to it if the new
one fails 7 times.
"""
import binascii
import fcntl
import hashlib
import os
import shutil
import subprocess
import sys
import urllib.request

OFF = 2048
MAGIC = b"\0AB0"
CHUNK = 4 << 20
KEEP = (
    "etc/k11c/cloud.json",
    "etc/wpa_supplicant/wpa_supplicant-nl80211-wlan0.conf",
    "etc/dropbear",
    "root/.ssh/authorized_keys",
)
MNT = "/run/k11c-ab-new"


def die(msg):
    print("k11c-ab-update: " + msg, file=sys.stderr)
    sys.exit(1)


def cmdline():
    with open("/proc/cmdline") as f:
        return dict(a.split("=", 1) for a in f.read().split() if "=" in a)


def part(name):
    for d in ("/dev/block/by-name", "/dev/disk/by-partlabel"):
        p = os.path.join(d, name)
        if os.path.exists(p):
            return os.path.realpath(p)
    die("partition %s not found" % name)


def part_size(dev):
    with open("/sys/class/block/%s/size" % os.path.basename(dev)) as f:
        return int(f.read()) * 512


def mounted_devs():
    with open("/proc/mounts") as f:
        return {os.path.realpath(line.split()[0]) for line in f if line.startswith("/dev/")}


def fetch(src):
    if not src.startswith(("http://", "https://")):
        if not os.path.isfile(src):
            die("no such file: " + src)
        return src
    os.makedirs("/userdata/k11c-ab", exist_ok=True)
    dst = os.path.join("/userdata/k11c-ab", os.path.basename(src.split("?")[0]) or "image")
    print("downloading %s -> %s" % (src, dst), flush=True)
    with urllib.request.urlopen(src, timeout=30) as r, open(dst + ".part", "wb") as f:
        shutil.copyfileobj(r, f, CHUNK)
    os.replace(dst + ".part", dst)
    return dst


def head(path, n):
    with open(path, "rb") as f:
        return f.read(n)


def write_verify(img, dev):
    size = part_size(img) if img.startswith("/dev/") else os.path.getsize(img)
    if size > part_size(dev):
        die("%s (%d bytes) does not fit %s (%d bytes)" % (img, size, dev, part_size(dev)))
    want = hashlib.sha256()
    print("writing %s -> %s (%d MiB)" % (img, dev, size >> 20), flush=True)
    with open(img, "rb") as src, open(dev, "r+b") as dst:
        while True:
            buf = src.read(CHUNK)
            if not buf:
                break
            want.update(buf)
            dst.write(buf)
        dst.flush()
        os.fsync(dst.fileno())
    with open("/proc/sys/vm/drop_caches", "w") as f:
        f.write("3\n")
    got = hashlib.sha256()
    left = size
    with open(dev, "rb") as f:
        while left:
            buf = f.read(min(CHUNK, left))
            if not buf:
                break
            got.update(buf)
            left -= len(buf)
    if got.digest() != want.digest():
        die("read-back of %s does not match %s" % (dev, img))
    print("verified sha256 %s" % want.hexdigest(), flush=True)


def new_root_path(rel):
    # Absolute symlinks inside the mounted image point at the running system,
    # so never follow one; a symlink in the last component is replaced
    # (e.g. Buildroot ships /etc/dropbear -> /var/run/dropbear).
    cur = MNT
    src_cur = ""
    parts = rel.split("/")
    for name in parts[:-1]:
        cur = os.path.join(cur, name)
        src_cur = src_cur + "/" + name
        if os.path.islink(cur):
            die("/%s in the new system is a symlink; not copying /%s" % (os.path.relpath(cur, MNT), rel))
        if not os.path.isdir(cur):
            mode = os.stat(src_cur).st_mode & 0o777 if os.path.isdir(src_cur) else 0o755
            os.mkdir(cur, mode)
            os.chmod(cur, mode)
    dst = os.path.join(cur, parts[-1])
    if os.path.islink(dst):
        os.unlink(dst)
    return dst


def keep_state(dev):
    os.makedirs(MNT, exist_ok=True)
    subprocess.run(["mount", "-t", "ext4", dev, MNT], check=True)
    try:
        for rel in KEEP:
            src = "/" + rel
            if os.path.isdir(src) and not os.path.islink(src):
                shutil.copytree(src, new_root_path(rel), symlinks=True, dirs_exist_ok=True)
            elif os.path.isfile(src):
                shutil.copy2(src, new_root_path(rel))
            else:
                continue
            print("kept /" + rel, flush=True)
        os.sync()
    finally:
        subprocess.run(["umount", MNT], check=True)


def crc32(data):
    return binascii.crc32(data) & 0xFFFFFFFF


def set_misc(cur, new):
    misc = part("misc")
    with open(misc, "rb") as f:
        f.seek(OFF)
        blob = bytearray(f.read(32))
    if blob[0:4] != MAGIC or int.from_bytes(blob[28:32], "big") != crc32(blob[:28]):
        die("misc has no valid AvbABData; refusing to guess")
    c, n = 8 + 4 * cur, 8 + 4 * new
    blob[n:n + 3] = bytes([15, 7, 0])
    # The running system booted, so it is a valid fallback.
    blob[c:c + 3] = bytes([14, 0, 1])
    blob[28:32] = crc32(blob[:28]).to_bytes(4, "big")
    with open(misc, "r+b") as f:
        f.seek(OFF)
        f.write(blob)
        f.flush()
        os.fsync(f.fileno())
    print("misc: slot %s priority 15 tries 7, slot %s priority 14 successful"
          % ("ab"[new], "ab"[cur]), flush=True)


def main():
    args = sys.argv[1:]
    if not args or args[0].startswith("-"):
        print(__doc__)
        return 2
    system_src, boot_src = args[0], None
    if "--boot" in args:
        i = args.index("--boot")
        if i + 1 >= len(args):
            die("--boot needs a file")
        boot_src = args[i + 1]

    lock = open("/run/k11c-ab-update.lock", "w")
    fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)

    cl = cmdline()
    suffix = cl.get("android_slotsufix") or cl.get("androidboot.slot_suffix")
    if suffix not in ("_a", "_b"):
        die("no slot suffix in /proc/cmdline")
    cur = 0 if suffix == "_a" else 1
    new = 1 - cur
    cur_sys, new_sys = part("system" + suffix), part("system_" + "ab"[new])
    new_boot = part("boot_" + "ab"[new])
    uuid = cl.get("root", "").replace("PARTUUID=", "")
    root = os.path.realpath("/dev/disk/by-partuuid/" + uuid) if uuid else ""
    if root != cur_sys:
        die("root=%s is not system%s (%s); slot layout unexpected" % (root, suffix, cur_sys))
    busy = mounted_devs()
    for dev in (new_sys, new_boot):
        if dev == root or dev in busy:
            die("%s is in use" % dev)

    system_img = fetch(system_src)
    if head(system_img, 1082)[1080:1082] != b"\x53\xef":
        die("%s is not an ext4 image" % system_img)
    boot_img = fetch(boot_src) if boot_src else part("boot" + suffix)
    if head(boot_img, 4) != b"\xd0\x0d\xfe\xed":
        die("%s is not a FIT boot image" % boot_img)

    print("running slot %s, installing into slot %s" % ("ab"[cur], "ab"[new]), flush=True)
    write_verify(system_img, new_sys)
    rc = subprocess.run(["e2fsck", "-fy", new_sys]).returncode
    if rc not in (0, 1):
        die("e2fsck %s returned %d" % (new_sys, rc))
    subprocess.run(["resize2fs", new_sys], check=True)
    if "--no-keep" not in args:
        keep_state(new_sys)
    if not boot_src:
        print("boot: copying the running slot's %s" % boot_img, flush=True)
    write_verify(boot_img, new_boot)
    set_misc(cur, new)
    if "--no-reboot" in args:
        print("done; reboot to try slot %s" % "ab"[new])
        return 0
    print("rebooting into slot %s" % "ab"[new], flush=True)
    subprocess.run(["systemctl", "reboot"], check=False)
    return 0


if __name__ == "__main__":
    sys.exit(main())
