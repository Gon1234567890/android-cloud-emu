#!/usr/bin/env bash
# 把 noVNC 地址+密码写成 commit status，这样**运行中**就能通过 API 读到，
# 不必等任务结束、也不必人去翻日志。
set -uo pipefail
[ -f /tmp/url.txt ] || exit 0
U=$(sed -n 's/^  地址： //p' /tmp/url.txt | head -1)
P=$(sed -n 's/^  密码： //p' /tmp/url.txt | head -1)
[ -n "${U:-}" ] || exit 0
D="${U} pass=${P}"; D="${D:0:140}"
export ANDROID_DESC="$D"
python3 - <<'PY'
import json, os, urllib.request
api, repo, sha, tok = (os.environ[k] for k in ("GH_API", "GH_REPO", "GH_SHA", "GH_RUNTIME_TOKEN"))
ctx = "cloud-android/access/" + (os.environ.get("GH_VARIANT") or "default")
body = json.dumps({"state": "success", "context": ctx,
                   "description": os.environ["ANDROID_DESC"]}).encode()
req = urllib.request.Request(
    f"{api}/repos/{repo}/statuses/{sha}", data=body, method="POST",
    headers={"Authorization": f"Bearer {tok}", "Accept": "application/vnd.github+json",
             "Content-Type": "application/json"})
try:
    with urllib.request.urlopen(req, timeout=30) as r:
        print("access status published:", r.status)
except Exception as e:
    print("publish failed (不影响模拟器本身):", e)
PY
