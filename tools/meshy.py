"""Meshy API client for THE FORGOTTEN (Godot). Key from MESHY_API_KEY only, never printed.

Every submit checks the balance first and refuses if it would cross the run's floor
(--floor, the balance at which the run's credit cap is reached). Task ids go to
assets/meshy/meshy_log.json; re-running a stage never resubmits: use `status`/`poll`.

  python tools/meshy.py balance
  python tools/meshy.py preview NAME "prompt" --model meshy-6-lite --polys 6000 [--apose] --floor 261
  python tools/meshy.py refine NAME "texture prompt" --floor 261
  python tools/meshy.py rig NAME --height 1.75 --floor 261
  python tools/meshy.py poll NAME STAGE            (STAGE = preview | refine | rig)
  python tools/meshy.py download NAME STAGE OUT.glb
"""
import argparse, json, os, sys, time, urllib.error, urllib.request

API = "https://api.meshy.ai/openapi"
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LOG = os.path.join(ROOT, "assets", "meshy", "meshy_log.json")
COST = {"preview:meshy-6-lite": 5, "preview:meshy-6": 20, "preview:latest": 20, "refine": 10, "rig": 5}
ENDPOINT = {"preview": "v2/text-to-3d", "refine": "v2/text-to-3d", "rig": "v1/rigging"}

KEY = (os.environ.get("MESHY_API_KEY") or "").strip()
if not KEY:
    sys.exit("MESHY_API_KEY not set")


def scrub(o):
    s = o if isinstance(o, str) else json.dumps(o)
    return s.replace(KEY, "<redacted>")


def call(method, path, payload=None):
    req = urllib.request.Request(API + "/" + path, method=method,
                                 data=json.dumps(payload).encode() if payload is not None else None,
                                 headers={"Authorization": "Bearer " + KEY, "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req, timeout=120) as r:
            b = r.read().decode()
            return r.status, (json.loads(b) if b.strip() else {})
    except urllib.error.HTTPError as e:
        b = e.read().decode(errors="replace")
        try:
            return e.code, json.loads(b)
        except Exception:
            return e.code, {"raw": b[:500]}


def load_log():
    if os.path.exists(LOG):
        return json.load(open(LOG))
    return {"jobs": {}, "balances": []}


def save_log(log):
    os.makedirs(os.path.dirname(LOG), exist_ok=True)
    json.dump(log, open(LOG, "w"), indent=2)


def balance(log=None):
    st, j = call("GET", "v1/balance")
    if st != 200:
        sys.exit("balance HTTP %s %s" % (st, scrub(j)))
    if log is not None:
        log["balances"].append({"at": time.strftime("%Y-%m-%dT%H:%M:%S"), "balance": j["balance"]})
        save_log(log)
    return j["balance"]


def guard(log, cost, floor):
    b = balance(log)
    print("BALANCE", b, "cost", cost, "floor", floor)
    if b - cost < floor:
        sys.exit("REFUSED: would cross the credit floor (%d - %d < %d)" % (b, cost, floor))


def submit(log, name, stage, path, payload, cost, floor):
    job = log["jobs"].setdefault(name, {})
    if stage in job:
        sys.exit("%s/%s already submitted (task %s): use poll, never resubmit" % (name, stage, job[stage]["task_id"]))
    guard(log, cost, floor)
    st, j = call("POST", path, payload)
    print("HTTP", st, scrub(j))
    if st not in (200, 202) or "result" not in j:
        sys.exit(1)
    job[stage] = {"task_id": j["result"], "submitted": time.strftime("%Y-%m-%dT%H:%M:%S"),
                  "request": {k: v for k, v in payload.items() if k != "model_url"}, "est_cost": cost}
    save_log(log)
    print("TASK", name, stage, j["result"])


def cmd_preview(a, log):
    p = {"mode": "preview", "prompt": a.prompt, "ai_model": a.model, "should_remesh": True,
         "topology": "triangle", "target_polycount": a.polys, "target_formats": ["glb"]}
    if a.apose:
        p["pose_mode"] = "a-pose"
    submit(log, a.name, "preview", ENDPOINT["preview"], p, COST["preview:" + a.model], a.floor)


def cmd_refine(a, log):
    prev = log["jobs"][a.name]["preview"]
    if prev.get("status") != "SUCCEEDED":
        sys.exit("preview not SUCCEEDED yet: poll it first")
    p = {"mode": "refine", "preview_task_id": prev["task_id"], "enable_pbr": True, "texture_prompt": a.prompt,
         "texture_resolution": "2k", "target_formats": ["glb"]}
    submit(log, a.name, "refine", ENDPOINT["refine"], p, COST["refine"], a.floor)


def cmd_rig(a, log):
    ref = log["jobs"][a.name]["refine"]
    if ref.get("status") != "SUCCEEDED":
        sys.exit("refine not SUCCEEDED yet: poll it first")
    p = {"input_task_id": ref["task_id"], "height_meters": a.height, "animation_type": "biped",
         "skeleton_template": "mixamo", "include_fingers": False}
    submit(log, a.name, "rig", ENDPOINT["rig"], p, COST["rig"], a.floor)


def cmd_poll(a, log):
    job = log["jobs"][a.name][a.stage]
    t_end = time.time() + a.timeout
    last = None
    while time.time() < t_end:
        st, j = call("GET", "%s/%s" % (ENDPOINT[a.stage], job["task_id"]))
        if st != 200:
            print("HTTP", st, scrub(j)); time.sleep(10); continue
        s = j.get("status")
        if s != last:
            print("STATUS", a.name, a.stage, s, j.get("progress")); last = s
        if s in ("SUCCEEDED", "FAILED", "CANCELED"):
            job["status"] = s
            job["consumed_credits"] = j.get("consumed_credits")
            job["result"] = {k: j.get(k) for k in ("model_urls", "result", "thumbnail_url", "task_error") if j.get(k) is not None}
            save_log(log)
            print("DONE", s, "consumed=%s" % j.get("consumed_credits"), scrub(j.get("task_error", "")))
            return
        time.sleep(a.interval)
    print("TIMEOUT last=%s (task still running; poll again later)" % last)


def cmd_download(a, log):
    job = log["jobs"][a.name][a.stage]
    r = job.get("result", {})
    url = None
    if a.stage == "rig":
        url = (r.get("result") or {}).get("rigged_character_glb_url")
    else:
        url = (r.get("model_urls") or {}).get("glb")
    if not url:
        sys.exit("no glb url in log for %s/%s" % (a.name, a.stage))
    os.makedirs(os.path.dirname(os.path.abspath(a.out)), exist_ok=True)
    with urllib.request.urlopen(url, timeout=300) as resp, open(a.out, "wb") as f:
        f.write(resp.read())
    print("DOWNLOADED", a.out, os.path.getsize(a.out))


def main():
    ap = argparse.ArgumentParser()
    sp = ap.add_subparsers(dest="cmd", required=True)
    sp.add_parser("balance")
    p = sp.add_parser("preview"); p.add_argument("name"); p.add_argument("prompt")
    p.add_argument("--model", default="meshy-6-lite"); p.add_argument("--polys", type=int, default=6000)
    p.add_argument("--apose", action="store_true"); p.add_argument("--floor", type=int, required=True)
    p = sp.add_parser("refine"); p.add_argument("name"); p.add_argument("prompt"); p.add_argument("--floor", type=int, required=True)
    p = sp.add_parser("rig"); p.add_argument("name"); p.add_argument("--height", type=float, default=1.75)
    p.add_argument("--floor", type=int, required=True)
    p = sp.add_parser("poll"); p.add_argument("name"); p.add_argument("stage")
    p.add_argument("--timeout", type=int, default=900); p.add_argument("--interval", type=int, default=15)
    p = sp.add_parser("download"); p.add_argument("name"); p.add_argument("stage"); p.add_argument("out")
    a = ap.parse_args()
    log = load_log()
    if a.cmd == "balance":
        print("BALANCE", balance(log)); return
    {"preview": cmd_preview, "refine": cmd_refine, "rig": cmd_rig, "poll": cmd_poll, "download": cmd_download}[a.cmd](a, log)


if __name__ == "__main__":
    main()
