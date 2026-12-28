"""Work 7 A3 — what existing tools report on the six vocabularies.

Run from the sempl/ root:

    uv run --no-project --with rdflib==7.1.4 --with owlready2==0.47 --with pyshacl==0.30.1 \
        python scripts/work7/baseline_tools.py [--no-oops]

Three tools, each recorded raw under records/work7/stage1/baseline/:

  owl     HermiT (bundled with owlready2): consistency and unsatisfiable classes
  shacl   pyshacl with the shapes each vocabulary publishes (schema.org only;
          the others publish none), run on the A4 grounding-case instance data
  oops    the OOPS! pitfall scanner web service, sent the content of each PUBLIC
          vocabulary file, unchanged (nothing private is sent)

The summary (summary.tsv) lists every finding with a keyword flag: does it
mention authorisation, approval, hand-over, sender or recipient? That flag is
only a first filter; the custody-gap table in the Stage 1 report is read by hand.
"""
import json
import re
import subprocess
import sys
import tempfile
import time
import urllib.request
from pathlib import Path

import rdflib

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "records/work7/stage1/baseline"
EXT = ROOT / "data/external"

VOCABS = {
    # name: (local file, rdflib format, public URL sent to OOPS!)
    "schemaorg": ("schemaorg/schemaorg-current-https.ttl", "turtle",
                  "https://schema.org/version/latest/schemaorg-current-https.rdf"),
    "provo": ("prov-o/prov-o.ttl", "turtle", "http://www.w3.org/ns/prov-o"),
    "org": ("w3c-org/org.ttl", "turtle", "http://www.w3.org/ns/org"),
    "odrl": ("odrl/ODRL22.ttl", "turtle", "https://www.w3.org/ns/odrl/2/ODRL22.ttl"),
    "pplan": ("p-plan/p-plan.owl", "xml", "http://purl.org/net/p-plan"),
    "dpv": ("dpv/dpv-owl.ttl", "turtle", "https://w3id.org/dpv/owl"),
}
KEYWORDS = re.compile(r"authori|approv|endors|hand.?over|handover|sender|recipient|delegat|"
                      r"permission|decision", re.I)


def owl_check(name, graph):
    """HermiT via owlready2, on an RDF/XML copy of the graph."""
    import owlready2
    with tempfile.TemporaryDirectory() as d:
        f = Path(d) / f"{name}.owl"
        graph.serialize(f, format="xml")
        world = owlready2.World()
        onto = world.get_ontology(f.as_uri()).load()
        t0 = time.time()
        try:
            with onto:
                owlready2.sync_reasoner_hermit(world, infer_property_values=False, debug=0)
            status = "consistent"
            unsat = sorted(str(c) for c in world.inconsistent_classes())
        except owlready2.OwlReadyInconsistentOntologyError as e:
            status, unsat = "inconsistent", [str(e)[:500]]
        except Exception as e:  # reasoner could not run: recorded, not hidden
            status, unsat = f"not_run: {type(e).__name__}: {str(e)[:300]}", []
        return {"tool": "owl_hermit", "vocab": name, "status": status,
                "seconds": round(time.time() - t0, 1), "unsatisfiable": unsat}


def oops_check(name, url, graph):
    # The service no longer accepts a URL ("Execution by ontology URI is not longer
    # allowed", 2026-11-11), so the content is sent: the PUBLIC file, unchanged, as RDF/XML.
    rdfxml = graph.serialize(format="xml")
    body = ("<?xml version=\"1.0\" encoding=\"UTF-8\"?><OOPSRequest>"
            f"<OntologyUrl></OntologyUrl><OntologyContent><![CDATA[{rdfxml}]]></OntologyContent>"
            "<Pitfalls></Pitfalls><OutputFormat>XML</OutputFormat></OOPSRequest>")
    req = urllib.request.Request("https://oops.linkeddata.es/rest", data=body.encode(),
                                 headers={"Content-Type": "application/xml",
                                          "User-Agent": "sempl-baseline"})
    try:
        with urllib.request.urlopen(req, timeout=600) as r:
            raw = r.read().decode("utf-8", "replace")
    except Exception as e:
        return {"tool": "oops", "vocab": name, "status": f"not_run: {e}", "pitfalls": []}, ""
    return parse_oops(name, raw), raw


def parse_oops(name, raw):
    pits = []
    for blk in re.findall(r"<oops:Pitfall>(.*?)</oops:Pitfall>", raw, re.S):
        g = lambda t: (re.search(rf"<oops:{t}>(.*?)</oops:{t}>", blk, re.S) or [None, ""])[1]
        pits.append({"code": g("Code"), "name": g("Name"), "importance": g("Importance"),
                     "affected": int(g("NumberAffectedElements") or 0),
                     "elements": re.findall(r"<oops:AffectedElement>(.*?)</oops:AffectedElement>", blk)})
    status = "ok" if "OOPSResponse" in raw else "unexpected_response: " + " ".join(re.sub(r"<[^>]+>", " ", raw).split())[:200]
    return {"tool": "oops", "vocab": name, "status": status, "pitfalls": pits}


def shacl_check():
    """schema.org's published shapes on the A4 grounding case (instance data)."""
    import pyshacl
    shapes = EXT / "schemaorg/schemaorg-shapes.shacl"
    case = ROOT / "records/work7/stage1/grounding/invoice_case.jsonld"
    if not case.exists():
        return {"tool": "shacl", "vocab": "schemaorg", "status": "not_run: no grounding case yet"}
    data = rdflib.Graph().parse(case, format="json-ld")
    conforms, _, text = pyshacl.validate(data, shacl_graph=rdflib.Graph().parse(shapes, format="turtle"),
                                         inference="none", abort_on_first=False)
    return {"tool": "shacl", "vocab": "schemaorg", "status": "ok", "conforms": bool(conforms),
            "report": text}


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    results = []
    for name, (rel, fmt, url) in VOCABS.items():
        g = rdflib.Graph().parse(EXT / rel, format=fmt)
        print(f"[{name}] {len(g)} triples", flush=True)
        results.append(owl_check(name, g))
        print(f"  owl: {results[-1]['status']} ({len(results[-1]['unsatisfiable'])} unsat)", flush=True)
        if "--no-oops" not in sys.argv:
            res, raw = oops_check(name, url, g)
            (OUT / f"oops_{name}.xml").write_text(raw)
            results.append(res)
            print(f"  oops: {res['status']} ({len(res['pitfalls'])} pitfalls)", flush=True)
    results.append(shacl_check())
    print(f"[shacl] {results[-1]['status']} conforms={results[-1].get('conforms')}", flush=True)
    (OUT / "results.json").write_text(json.dumps(results, indent=1))
    with open(OUT / "summary.tsv", "w") as f:
        f.write("tool\tvocab\tstatus\tfinding\taffected\tcustody_keyword\n")
        for r in results:
            if r["tool"] == "oops":
                for p in r["pitfalls"]:
                    text = p["name"] + " " + " ".join(p["elements"])
                    f.write(f"oops\t{r['vocab']}\t{r['status']}\t{p['code']} {p['name']}\t"
                            f"{p['affected']}\t{bool(KEYWORDS.search(text))}\n")
                if not r["pitfalls"]:
                    f.write(f"oops\t{r['vocab']}\t{r['status']}\t-\t0\tFalse\n")
            elif r["tool"] == "owl_hermit":
                f.write(f"owl\t{r['vocab']}\t{r['status']}\tunsatisfiable classes\t"
                        f"{len(r['unsatisfiable'])}\t{any(KEYWORDS.search(u) for u in r['unsatisfiable'])}\n")
            else:
                f.write(f"shacl\t{r['vocab']}\t{r['status']}\tconforms={r.get('conforms')}\t-\t"
                        f"{bool(KEYWORDS.search(r.get('report', '')))}\n")


if __name__ == "__main__":
    main()
