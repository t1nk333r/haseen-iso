#!/usr/bin/env python3
"""Talk to the lab VM's QMP socket: take a screenshot, type text, press keys.

  qmp.py SOCK shot OUT.png
  qmp.py SOCK type 'text'      (letters, digits, space and common symbols)
  qmp.py SOCK key ret          (a QEMU qcode)
"""
import json, socket, struct, sys, time, zlib

def qmp(sock_path):
    s = socket.socket(socket.AF_UNIX)
    s.connect(sock_path)
    f = s.makefile("rw")
    json.loads(f.readline())
    def cmd(name, **args):
        f.write(json.dumps({"execute": name, "arguments": args}) + "\n"); f.flush()
        while True:
            r = json.loads(f.readline())
            if "return" in r or "error" in r:
                return r
    cmd("qmp_capabilities")
    return cmd

def ppm_to_png(src, dst):
    data = open(src, "rb").read()
    parts = data.split(b"\n", 3)
    w, h = map(int, parts[1].split())
    px = parts[3]
    raw = b"".join(b"\0" + px[y * w * 3:(y + 1) * w * 3] for y in range(h))
    def chunk(t, d):
        c = struct.pack(">I", len(d)) + t + d
        return c + struct.pack(">I", zlib.crc32(t + d) & 0xffffffff)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(raw, 6)) + chunk(b"IEND", b"")
    open(dst, "wb").write(png)

SHIFTED = {'!': '1', '@': '2', '#': '3', '$': '4', '%': '5', '^': '6', '&': '7',
           '*': '8', '(': '9', ')': '0', '_': 'minus', '+': 'equal', ':': 'semicolon',
           '"': 'apostrophe', '<': 'comma', '>': 'dot', '?': 'slash', '|': 'backslash',
           '~': 'grave_accent', '{': 'bracket_left', '}': 'bracket_right'}
PLAIN = {' ': 'spc', '-': 'minus', '=': 'equal', ';': 'semicolon', "'": 'apostrophe',
         ',': 'comma', '.': 'dot', '/': 'slash', '\\': 'backslash', '`': 'grave_accent',
         '[': 'bracket_left', ']': 'bracket_right', '\n': 'ret'}

def keys_for(ch):
    if ch.isalpha() and ch.isupper():
        return ["shift", ch.lower()]
    if ch.isalnum():
        return [ch]
    if ch in SHIFTED:
        return ["shift", SHIFTED[ch]]
    return [PLAIN[ch]]

def send(cmd, keys):
    cmd("send-key", keys=[{"type": "qcode", "data": k} for k in keys])
    time.sleep(0.05)

if __name__ == "__main__":
    sock, action = sys.argv[1], sys.argv[2]
    cmd = qmp(sock)
    if action == "shot":
        cmd("screendump", filename="/tmp/qmp-shot.ppm")
        time.sleep(0.5)
        ppm_to_png("/tmp/qmp-shot.ppm", sys.argv[3])
    elif action == "type":
        for ch in sys.argv[3]:
            send(cmd, keys_for(ch))
    elif action == "key":
        send(cmd, sys.argv[3:])
