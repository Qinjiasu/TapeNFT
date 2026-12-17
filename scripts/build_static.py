"""Step 2/2 — build the tables the app ships with.

Reads scripts/build/meta.jsonl (from fetch_meta.py), sweeps X Layer ownership for the
holder snapshot and writes:
  Resources/rarity.json  (7,000 tokens: avatar tier, netlist group, edition index)
  Resources/artwork.txt  (one "id sha256" line per token, for the official artwork URL)

Everything comes from official sources only:
  * X Layer RPC (Multicall3 ownerOf) for ownership
  * nft.taperelay.com tokenURI metadata (already in meta.jsonl) for avatar rarity + netlist edition
"""
import json, os, urllib.request, time
from eth_abi import encode as abi_encode, decode as abi_decode
from collections import Counter, defaultdict

RPC = "https://rpc.xlayer.tech"
MC = "0xcA11bde05977b3631167028862bE2a173976CA11"
CONTRACT = "0x0e91460d6823c711643e650a9a4c0cc21de41614"
DEAD = "0x000000000000000000000000000000000000dead"
BASE = os.path.dirname(os.path.abspath(__file__))
BUILD = os.path.join(BASE, "build")
RES = os.path.join(os.path.dirname(BASE), "Resources")

TIERS = ["普通", "稀有", "史诗", "传奇", "独立设计"]


def rpc_call(to, data, timeout=180):
    body = json.dumps({"jsonrpc": "2.0", "id": 1, "method": "eth_call",
                       "params": [{"to": to, "data": data}, "latest"]}).encode()
    req = urllib.request.Request(RPC, data=body, headers={"Content-Type": "application/json"})
    return json.loads(urllib.request.urlopen(req, timeout=timeout).read())


def owners_of(ids):
    out = {}
    for start in range(0, len(ids), 2000):
        chunk = ids[start:start + 2000]
        calls = [(CONTRACT, True, bytes.fromhex("6352211e" + "%064x" % i)) for i in chunk]
        data = "0x82ad56cb" + abi_encode(["(address,bool,bytes)[]"], [calls]).hex()
        r = rpc_call(MC, data)
        dec = abi_decode(["(bool,bytes)[]"], bytes.fromhex(r["result"][2:]))[0]
        for tid, (ok, ret) in zip(chunk, dec):
            if ok and len(ret) == 32:
                out[tid] = "0x" + ret[-20:].hex()
    return out


def main():
    recs = [json.loads(l) for l in open(os.path.join(BUILD, "meta.jsonl"), encoding="utf-8")]
    recs = [r for r in recs if "error" not in r]
    recs.sort(key=lambda r: r["id"])
    print("meta records", len(recs))

    # netlist groups: identical netlist sha256 -> one group
    groups, gid = [], {}
    for r in recs:
        key = r["nsha"]
        if key not in gid:
            gid[key] = len(groups)
            groups.append([r["of"], r["nand"], r["latch"]])
    print("netlist groups", len(groups))

    tokens = []
    for r in recs:
        tc = TIERS.index(r["tier"]) if r["tier"] in TIERS else 0
        tokens.append([r["id"], tc, gid[r["nsha"]], r["idx"]])
    tokens_str = "|".join("%d,%d,%d,%d" % tuple(t) for t in tokens)

    # ownership -> holder snapshot
    ids = [r["id"] for r in recs]
    t0 = time.time()
    own = owners_of(ids)
    print("owners fetched", len(own), "in %.1fs" % (time.time() - t0))
    counts = Counter(o for o in own.values() if o.lower() != DEAD)
    holders = [{"address": a, "count": c} for a, c in counts.most_common(40)]
    print("unique holders", len(counts), "top", [(h["address"][:8], h["count"]) for h in holders[:5]])

    # artwork index: id -> official artwork sha256
    with open(os.path.join(RES, "artwork.txt"), "w", encoding="utf-8") as f:
        for r in recs:
            if r.get("img"):
                f.write("%d %s\n" % (r["id"], r["img"][2:]))
    print("artwork.txt written")

    # netlist tier stats (for the UI labels / verification)
    net_tiers = defaultdict(int)
    for r in recs:
        of = r["of"]
        if of == 1:
            net_tiers["神话档"] += 1
        elif of in (5, 6):
            net_tiers["传说档"] += 1
        elif of in (24, 25):
            net_tiers["史诗档"] += 1
        elif of == 50:
            net_tiers["稀有档"] += 1
        else:
            net_tiers["普通档"] += 1
    print("netlist tier counts", dict(net_tiers))
    print("avatar tier counts", dict(Counter(TIERS[t[1]] for t in tokens)))

    out = {
        "built": time.strftime("%Y-%m-%d %H:%M", time.gmtime(time.time() + 8 * 3600)),
        "supply": len(recs),
        "tiers": TIERS,
        "groups": groups,
        "tokens": tokens_str,
        "holders": holders,
        "holder_total": len(counts),
        "net_tiers": dict(net_tiers),
    }
    os.makedirs(RES, exist_ok=True)
    json.dump(out, open(os.path.join(RES, "rarity.json"), "w"), ensure_ascii=False, separators=(",", ":"))
    print("tokens_str bytes", len(tokens_str.encode()), "file bytes",
          os.path.getsize(os.path.join(RES, "rarity.json")))


if __name__ == "__main__":
    main()
