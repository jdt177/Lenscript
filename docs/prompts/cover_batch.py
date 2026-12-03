# -*- coding: utf-8 -*-
"""通过 magpie 本地网关 /v1/images/generations 批量生成 56 张技能封面。"""
import json, os, base64, urllib.request, concurrent.futures, time

BASE = r"F:\Harness\APPs\Lenscript_Flutter"
OUT = os.path.join(BASE, "assets", "skills", "covers")
URL = "http://127.0.0.1:3425/v1/images/generations"
rows = json.load(open(os.path.join(BASE, "docs", "prompts", "covers_manifest.json"), encoding="utf-8"))


def gen(row):
    fid = row["file"]
    dest = os.path.join(OUT, "cover_%s.png" % fid)
    if os.path.exists(dest) and os.path.getsize(dest) > 10000:
        return (fid, "skip-exists", os.path.getsize(dest))
    body = json.dumps({"model": "codex/gpt-image-2", "prompt": row["prompt"], "n": 1, "size": "1024x1024"}).encode("utf-8")
    for attempt in range(3):
        try:
            req = urllib.request.Request(URL, data=body, headers={"Content-Type": "application/json"})
            with urllib.request.urlopen(req, timeout=300) as resp:
                d = json.loads(resp.read().decode("utf-8"))
            item = d["data"][0]
            if item.get("b64_json"):
                raw = base64.b64decode(item["b64_json"])
            elif item.get("url"):
                with urllib.request.urlopen(item["url"], timeout=120) as r2:
                    raw = r2.read()
            else:
                raise RuntimeError("no image in response")
            with open(dest, "wb") as f:
                f.write(raw)
            return (fid, "ok", len(raw))
        except Exception as e:
            if attempt == 2:
                return (fid, "FAIL:%s" % str(e)[:120], 0)
            time.sleep(3)


results = []
with concurrent.futures.ThreadPoolExecutor(max_workers=5) as ex:
    futs = {ex.submit(gen, r): r for r in rows}
    for i, fut in enumerate(concurrent.futures.as_completed(futs), 1):
        res = fut.result()
        results.append(res)
        print("[%02d/%d] %s -> %s (%s)" % (i, len(rows), res[0], res[1], res[2]), flush=True)

ok = sum(1 for r in results if r[1] in ("ok", "skip-exists"))
fail = [r for r in results if r[1].startswith("FAIL")]
print("DONE ok=%d fail=%d total=%d" % (ok, len(fail), len(results)), flush=True)
for f in fail:
    print(" FAILED", f[0], f[1], flush=True)
