"""Work 7 S2-0 — the systematic search (pre-registered queries).

DEVIATION (recorded): the claim-spec named DBLP; on 2026-11-11 its API and both mirrors
answered with a bot-check page, so the same queries run against OpenAlex (title and
abstract search, relevance order, the first 200 per query, 2015-2026). No API key or
contact address is sent.

    python3 scripts/work7/s2_0_search.py            # fetches once, then replays
    python3 scripts/work7/s2_0_search.py --refetch  # fetch again (new date)

Raw replies go to records/work7/stage2/search/raw/<query>.json (kept for replay); the
de-duplicated hit list, 2015-2026, goes to hits.tsv. Only the public OpenAlex API is called,
with a generic client name.
"""
import json
import re
import sys
import time
import urllib.parse
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "records/work7/stage2/search"
QUERIES = ["ontology completeness", "ontology coverage evaluation", "construct deficit",
           "representational analysis ontology", "ontology requirements process model",
           "vocabulary expressiveness evaluation", "competency questions generation evaluation",
           "ontology gap detection"]


def fetch(q):
    url = "https://api.openalex.org/works?" + urllib.parse.urlencode(
        {"search": q, "per-page": 200, "filter": "publication_year:2015-2026",
         "select": "id,display_name,publication_year,primary_location,abstract_inverted_index,doi"})
    req = urllib.request.Request(url, headers={"User-Agent": "research-literature-search"})
    with urllib.request.urlopen(req, timeout=120) as r:
        return json.loads(r.read().decode())


def main():
    (OUT / "raw").mkdir(parents=True, exist_ok=True)
    hits = {}
    for q in QUERIES:
        f = OUT / "raw" / (re.sub(r"\W+", "_", q) + ".json")
        if not f.exists() or "--refetch" in sys.argv:
            f.write_text(json.dumps(fetch(q), indent=0))
            time.sleep(2)
        data = json.loads(f.read_text())
        hs = data.get("results", [])
        n = 0
        for i in hs:
            y = int(i.get("publication_year") or 0)
            if not 2015 <= y <= 2026:
                continue
            key = i["id"].rsplit("/", 1)[-1]
            title = re.sub(r"\s+", " ", i.get("display_name") or "").strip()
            loc = (i.get("primary_location") or {}).get("source") or {}
            inv = i.get("abstract_inverted_index") or {}
            words = sorted((p, w) for w, ps in inv.items() for p in ps)
            abstract = " ".join(w for _, w in words)[:600]
            rec = hits.setdefault(key, {"title": title, "year": y, "venue": loc.get("display_name", ""),
                                        "url": i.get("doi") or i["id"], "abstract": abstract, "queries": []})
            rec["queries"].append(q)
            n += 1
        print(f"{q!r}: {len(hs)} hits, {n} in 2015-2026")
    with open(OUT / "hits.tsv", "w") as f:
        f.write("key\tyear\tvenue\ttitle\turl\tqueries\tabstract\n")
        for k in sorted(hits):
            r = hits[k]
            v = r["venue"] if isinstance(r["venue"], str) else ",".join(r["venue"])
            u = r["url"] if isinstance(r["url"], str) else r["url"][0]
            a = r["abstract"].replace("\t", " ").replace("\n", " ")
            f.write(f"{k}\t{r['year']}\t{v}\t{r['title']}\t{u}\t{'; '.join(r['queries'])}\t{a}\n")
    print(len(hits), "unique hits")


if __name__ == "__main__":
    main()
