"""Step 1/2 — one-time fetch of the official TapeCode-Test1 metadata.

Run from the repo root:  python3 scripts/fetch_meta.py 2000   (repeat until it stops adding)
Outputs scripts/build/live_ids.json and scripts/build/meta.jsonl, which step 2 turns into
Resources/rarity.json and Resources/artwork.txt.

Original docstring: one-time build of the official TapeCode-Test1 static dataset.

Sources (official only):
  * X Layer RPC eth_call via Multicall3 -> which tokenIds are live (7000 of 10000)
  * tokenURI metadata on nft.taperelay.com -> avatar rarity + netlist edition (index/of)
Output: scratch-tapenft/live_ids.json and scratch-tapenft/meta.jsonl (resumable)
"""
import json, os, sys, urllib.request, time
from concurrent.futures import ThreadPoolExecutor
from eth_abi import encode as abi_encode, decode as abi_decode

RPC = "https://rpc.xlayer.tech"
MC = "0xcA11bde05977b3631167028862bE2a173976CA11"
CONTRACT = "0x0e91460d6823c711643e650a9a4c0cc21de41614"
META = "https://nft.taperelay.com/tct1/1ac12328e579f247b66594163f0fcd833d08c3d15304f4ea4c7237c5390ad1a8/{}"
BASE = os.path.dirname(os.path.abspath(__file__))
OUT_DIR = os.path.join(BASE, "build")

def rpc_call(to, data, timeout=180):
    body = json.dumps({"jsonrpc": "2.0", "id": 1, "method": "eth_call",
                       "params": [{"to": to, "data": data}, "latest"]}).encode()
    req = urllib.request.Request(RPC, data=body, headers={"Content-Type": "application/json"})
    return json.loads(urllib.request.urlopen(req, timeout=timeout).read())

DEAD = "0x000000000000000000000000000000000000dead"

def live_ids():
    path = os.path.join(OUT_DIR, "live_ids.json")
    if os.path.exists(path):
        return json.load(open(path))
    os.makedirs(OUT_DIR, exist_ok=True)
    ids = []
    dead = 0
    for start in range(1, 10001, 2000):
        chunk = list(range(start, min(start + 2000, 10001)))
        calls = [(CONTRACT, True, bytes.fromhex("6352211e" + "%064x" % i)) for i in chunk]
        data = "0x82ad56cb" + abi_encode(["(address,bool,bytes)[]"], [calls]).hex()
        r = rpc_call(MC, data)
        dec = abi_decode(["(bool,bytes)[]"], bytes.fromhex(r["result"][2:]))[0]
        for tid, (ok, ret) in zip(chunk, dec):
            owner = "0x" + ret[-20:].hex() if ok and len(ret) == 32 else ""
            if owner.lower() == DEAD:
                dead += 1
            elif owner:
                ids.append(tid)
        print("scanned", chunk[0], "-", chunk[-1], "live so far", len(ids), "dead", dead, flush=True)
    json.dump(ids, open(path, "w"))
    return ids

def fetch_one(tid):
    for attempt in range(3):
        try:
            req = urllib.request.Request(META.format(tid), headers={"User-Agent": "Mozilla/5.0"})
            raw = urllib.request.urlopen(req, timeout=25).read()
            j = json.loads(raw)
            attrs = {a["trait_type"]: a["value"] for a in j.get("attributes", [])}
            tap = j.get("tap") or {}
            ed = tap.get("edition") or {}
            nl = tap.get("netlist") or {}
            return {
                "id": tid,
                "tier": attrs.get("稀有等级", ""),
                "idx": ed.get("index"),
                "of": ed.get("of"),
                "nand": nl.get("nand"),
                "latch": nl.get("latch"),
                "nsha": (nl.get("sha256") or "")[:18],
                "img": (tap.get("image") or {}).get("sha256", ""),
            }
        except Exception as e:
            if attempt == 2:
                return {"id": tid, "error": str(e)[:120]}
            time.sleep(0.6 + attempt)

def main(limit):
    ids = live_ids()
    print("live ids", len(ids), flush=True)
    done = set()
    path = os.path.join(OUT_DIR, "meta.jsonl")
    if os.path.exists(path):
        for line in open(path, encoding="utf-8"):
            try:
                done.add(json.loads(line)["id"])
            except Exception:
                pass
    todo = [i for i in ids if i not in done][:limit]
    print("todo", len(todo), "already", len(done), flush=True)
    if not todo:
        return
    os.makedirs(OUT_DIR, exist_ok=True)
    t0 = time.time()
    with open(path, "a", encoding="utf-8") as f, ThreadPoolExecutor(max_workers=12) as ex:
        for n, rec in enumerate(ex.map(fetch_one, todo), 1):
            f.write(json.dumps(rec, ensure_ascii=False) + "\n")
            if n % 200 == 0:
                f.flush()
                print(n, f"{time.time()-t0:.0f}s", flush=True)
    print("done", len(todo), f"{time.time()-t0:.0f}s", flush=True)

if __name__ == "__main__":
    main(int(sys.argv[1]) if len(sys.argv) > 1 else 2000)
