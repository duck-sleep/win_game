#!/usr/bin/env python3
import os
import subprocess
import sys

root = sys.argv[1]
img = sys.argv[2]
cmds = ["set_inode_field . uid 0", "set_inode_field . gid 0"]
for dirpath, dirnames, filenames in os.walk(root, followlinks=False):
    rel = os.path.relpath(dirpath, root)
    names = list(dirnames) + list(filenames)
    base = "" if rel == "." else rel.replace("\\", "/")
    for name in names:
        path = name if not base else base + "/" + name
        quoted = '"' + path.replace('"', "") + '"'
        cmds.append("set_inode_field %s uid 0" % quoted)
        cmds.append("set_inode_field %s gid 0" % quoted)
cmdfile = img + ".uidcmds"
with open(cmdfile, "w", newline="\n") as f:
    f.write("\n".join(cmds) + "\n")
print("commands", len(cmds))
subprocess.check_call(["debugfs", "-w", "-f", cmdfile, img])
print("UID_OK")
