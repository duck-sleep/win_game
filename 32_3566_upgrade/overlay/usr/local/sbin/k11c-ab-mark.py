#!/usr/bin/python3
# Mark the booted A/B slot successful in misc, at the Android AVB offset.
# Without this, U-Boot gives each slot 7 tries and then stops booting it.
import binascii
import os
import sys
import time

OFF = 2048
PATHS = ("/dev/block/by-name/misc", "/dev/disk/by-partlabel/misc")
MAGIC = b"\0AB0"


def crc32(data):
    return binascii.crc32(data) & 0xFFFFFFFF


def valid(blob):
    if len(blob) != 32 or blob[0:4] != MAGIC:
        return False
    stored = int.from_bytes(blob[28:32], "big")
    return stored == crc32(blob[:28])


def booted_slot():
    # When the higher-priority slot runs out of tries U-Boot falls back to the
    # other one, so priority alone does not say which slot is running.
    with open("/proc/cmdline") as handle:
        for arg in handle.read().split():
            if arg.startswith(("android_slotsufix=", "androidboot.slot_suffix=")):
                suffix = arg.split("=", 1)[1]
                if suffix in ("_a", "_b"):
                    return 0 if suffix == "_a" else 1
    return None


def misc_path():
    for _ in range(50):
        for path in PATHS:
            if os.path.exists(path):
                return path
        time.sleep(0.1)
    return None


def main():
    slot = booted_slot()
    if slot is None:
        print("k11c-ab-mark: no slot suffix in /proc/cmdline", file=sys.stderr)
        return 1
    path = misc_path()
    if path is None:
        print("k11c-ab-mark: misc partition not found", file=sys.stderr)
        return 1
    with open(path, "rb") as handle:
        handle.seek(OFF)
        blob = bytearray(handle.read(32))
    if not valid(blob):
        print("k11c-ab-mark: no valid AvbABData in misc, leaving it alone", file=sys.stderr)
        return 1
    base = 8 + 4 * slot
    if blob[base + 2] == 1 and blob[base + 1] == 0:
        return 0
    blob[base + 1] = 0  # tries_remaining cleared once successful
    blob[base + 2] = 1  # successful_boot
    blob[28:32] = crc32(blob[:28]).to_bytes(4, "big")
    with open(path, "r+b") as handle:
        handle.seek(OFF)
        handle.write(blob)
        handle.flush()
        os.fsync(handle.fileno())
    print("k11c-ab-mark: slot %s marked successful" % "ab"[slot])
    return 0


if __name__ == "__main__":
    sys.exit(main())
