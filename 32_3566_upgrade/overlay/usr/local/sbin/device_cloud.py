#!/usr/bin/env python3
"""Claim this board on the public JetKVM cloud.

  serve                   HTTP on :8010. The page sends the browser to Google login at
                          api.jetkvm.com with {deviceId, returnTo}; the cloud redirects
                          back to /adopt?tempToken=... . The board exchanges the one-time
                          token for a secretToken, writes STATE and starts k11c-cloud.
  exchange TEMP [DEVID]   Same exchange from any machine with Python and HTTPS. Prints the
                          JSON to put in /etc/k11c/cloud.json.

STATE comes from env K11C_STATE (default /etc/k11c/cloud.json).

SKU is "k11c-rk3566" (unknown to their cloud -> ignored). NEVER send "jetkvm-v2":
their SKUS table maps that SKU to an RV1106 system image; an OTA to this board bricks it.
deviceId is this board's chip serial from /proc/cpuinfo.
"""
import json
import os
import re
import subprocess
import sys
import threading
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlparse, parse_qs

CLOUD = "https://api.jetkvm.com"
SKU = "k11c-rk3566"
STATE = os.environ.get("K11C_STATE", "/etc/k11c/cloud.json")
PENDING = "/tmp/k11c-adopt.json"
CA_FILE = "/etc/ssl/certs/ca-certificates.crt"
PORT = 8010


def device_id():
    try:
        txt = open("/proc/cpuinfo").read()
        m = re.search(r"Serial\s*:\s*(\S+)", txt)
        if m:
            return m.group(1)
    except OSError:
        pass
    return "unknown_device_id"


def exchange(temp):
    """Return the secretToken for a one-time tempToken. Raises on any failure."""
    import ssl  # Buildroot Python without _ssl fails here

    ctx = ssl.create_default_context(cafile=CA_FILE if os.path.exists(CA_FILE) else None)
    req = urllib.request.Request(CLOUD + "/devices/token",
                                 data=json.dumps({"tempToken": temp}).encode(), method="POST")
    req.add_header("Content-Type", "application/json")
    with urllib.request.urlopen(req, timeout=15, context=ctx) as r:
        body = r.read().decode()
    secret = json.loads(body).get("secretToken", "")
    if not secret:
        raise RuntimeError("no secretToken in reply: %s" % body[:200])
    return secret


def write_state(dev, secret):
    os.makedirs(os.path.dirname(STATE), exist_ok=True)
    tmp = STATE + ".tmp"
    fd = os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    with os.fdopen(fd, "w") as f:
        json.dump({"deviceId": dev, "sku": SKU, "secretToken": secret}, f)
        f.flush()
        os.fsync(f.fileno())
    os.replace(tmp, STATE)


PAGE = """<!doctype html><meta charset=utf-8><title>JetKVM 认领</title>
<style>body{font:16px/1.6 system-ui;margin:3em auto;max-width:44em;padding:0 1em}
code{background:#eee;padding:.1em .3em}td,th{border:1px solid #ccc;padding:.3em .6em}</style>
<h2>把这台板子认领到 JetKVM 云</h2>
<table>
<tr><th>deviceId</th><td><code>%s</code></td></tr>
<tr><th>SKU</th><td><code>%s</code></td></tr>
</table>
<p>下一步用 Google 登录。登录的账号就是以后在 app.jetkvm.com 看到这台设备的账号。</p>
<form action="https://api.jetkvm.com/oidc/google" method="POST">
  <input type="hidden" name="deviceId" value="%s">
  <input type="hidden" name="returnTo" value="%s">
  <button style="font-size:1.1em;padding:.6em 1.2em">用 Google 登录并认领</button>
</form>
"""


class H(BaseHTTPRequestHandler):
    def _send(self, code, text):
        b = text.encode()
        self.send_response(code)
        self.send_header("Content-Type", "text/html; charset=utf-8")
        self.send_header("Content-Length", str(len(b)))
        self.end_headers()
        self.wfile.write(b)

    def do_GET(self):
        u = urlparse(self.path)
        if u.path == "/":
            host = self.headers.get("Host") or "localhost:%d" % PORT
            rt = "http://%s/adopt" % host
            dev = device_id()
            self._send(200, PAGE % (dev, SKU, dev, rt))
            return
        if u.path != "/adopt":
            self._send(404, "not found")
            return
        q = parse_qs(u.query)
        temp = (q.get("tempToken") or [""])[0]
        dev = (q.get("deviceId") or [""])[0] or device_id()
        if not temp:
            self._send(400, "<h3>回调里没有 tempToken</h3><pre>%s</pre>" % self.path)
            return
        try:
            secret = exchange(temp)
        except Exception as e:
            with open(PENDING, "w") as f:
                json.dump({"tempToken": temp, "deviceId": dev, "sku": SKU}, f)
            os.chmod(PENDING, 0o600)
            print("[adopt] exchange on board failed: %r; token saved to %s" % (e, PENDING), flush=True)
            self._send(502, "<h3>板子自己换令牌失败</h3><pre>%s</pre>"
                            "<p>一次性令牌几分钟内有效。在电脑上运行：</p>"
                            "<pre>python3 device_cloud.py exchange %s %s</pre>"
                            "<p>把输出写成板上的 <code>%s</code>（权限 0600），然后 "
                            "<code>systemctl start k11c-cloud</code>。</p>"
                            % (e, temp, dev, STATE))
            return
        write_state(dev, secret)
        print("[adopt] secretToken saved to %s for %s" % (STATE, dev), flush=True)
        subprocess.run(["systemctl", "start", "--no-block", "k11c-cloud.service"], check=False)
        self._send(200, "<h3>认领完成</h3><p>deviceId <code>%s</code></p>"
                        "<p>板子正在连云。稍后用同一个 Google 账号打开 "
                        "<a href='https://app.jetkvm.com'>app.jetkvm.com</a>。</p>" % dev)
        # The claim page is only needed until the board has a token.
        threading.Thread(target=self.server.shutdown, daemon=True).start()

    def log_message(self, fmt, *args):
        print("[http] " + fmt % args, flush=True)


def main():
    mode = sys.argv[1] if len(sys.argv) > 1 else "serve"
    if mode == "serve":
        print("[http] serving on 0.0.0.0:%d  deviceId=%s  state=%s" % (PORT, device_id(), STATE), flush=True)
        ThreadingHTTPServer(("0.0.0.0", PORT), H).serve_forever()
        return 0
    if mode == "exchange" and len(sys.argv) >= 3:
        dev = sys.argv[3] if len(sys.argv) > 3 else device_id()
        print(json.dumps({"deviceId": dev, "sku": SKU, "secretToken": exchange(sys.argv[2])}))
        return 0
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main())
