"""Work 7 S2-7, the second route: an independent scan of the vocabularies for grade stems.

    uv run --no-project --with rdflib==7.1.4 python -I scripts/work7/s2_7_route2.py

Reads the stored vocabulary files with rdflib (not SWI-Prolog's semweb), keeps every IRI
subject that has an rdf:type and lies in a profile's namespaces, splits its local name with
a regular expression (not the Prolog tokeniser) and matches the pre-registered stems
(docs/sempl_next_steps.md, "S2-7"). Writes records/work7/stage2/s2_7_grades/route2.tsv.
"""
import re
from pathlib import Path

import rdflib
from rdflib import RDF

ROOT = Path(__file__).resolve().parents[2]
EXT = ROOT / "data/external"
FILES = [("schemaorg/schemaorg-current-https.ttl", "turtle"), ("prov-o/prov-o.ttl", "turtle"),
         ("p-plan/p-plan.owl", "xml"), ("odrl/ODRL22.ttl", "turtle"), ("dpv/dpv-owl.ttl", "turtle")]
NS = {"schemaorg": ["https://schema.org/"], "provo": ["http://www.w3.org/ns/prov#"],
      "pplan": ["http://purl.org/net/p-plan#", "http://www.w3.org/ns/prov#"],
      "odrl": ["http://www.w3.org/ns/odrl/2/"], "dpv": ["https://w3id.org/dpv/owl#"]}
STEMS = {"held": ["hold", "own", "possess", "custod", "keep", "kept"],
         "between": ["transit", "intransit", "offer", "dispatch", "deliver", "shipment", "shipping", "shipped",
                     "consign", "enroute", "handover", "handoff", "pending"],
         "released": ["releas", "relinquish", "surrender", "return", "dispos", "abandon"]}
# Acronym runs (XMLHttp -> XML, Http), capitalised words, lower-case runs, digit runs.
TOKEN = re.compile(r"[A-Z]+(?=[A-Z][a-z])|[A-Z]?[a-z]+|[A-Z]+|[0-9]+")


def tokens(local):
    return [t.lower() for t in TOKEN.findall(local)]


def main():
    g = rdflib.Graph()
    for rel, fmt in FILES:
        g.parse(EXT / rel, format=fmt)
    typed = {s for s in g.subjects(RDF.type, None) if isinstance(s, rdflib.URIRef)}
    out = set()
    for p, nss in NS.items():
        for s in typed:
            iri = str(s)
            ns = next((n for n in nss if iri.startswith(n)), None)
            if ns is None or iri == ns:
                continue
            local = iri[len(ns):]
            ts = tokens(local)
            for grade, stems in STEMS.items():
                if any(t.startswith(st) for t in ts for st in stems):
                    out.add((p, grade, local))
    dest = ROOT / "records/work7/stage2/s2_7_grades/route2.tsv"
    with open(dest, "w") as f:
        f.write("profile\tgrade\tterm\n")
        for row in sorted(out):
            f.write("\t".join(row) + "\n")
    print(len(out), "matches")


if __name__ == "__main__":
    main()
