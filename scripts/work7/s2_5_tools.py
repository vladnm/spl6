"""Work 7 S2-5 — the existing tools on the same seeded removals as SEMPL.

    uv run --no-project --with rdflib==7.1.4 --with owlready2==0.47 --with pyshacl==0.30.1 \
        python scripts/work7/s2_5_tools.py

Reads records/work7/stage2/benchmark/seeded.tsv (written by s2_5_sempl_side.pl), applies
each removal to the vocabulary graph (every attachment triple of the property:
schema:domainIncludes for schema.org, rdfs:domain otherwise), and runs:

  HermiT   every removal; detection = consistency or the unsatisfiable set changes
  OOPS!    the OWL vocabularies (PROV-O, ORG, ODRL): detection = a pitfall finding absent
           on the intact file that names the removed property or a class it attached to
           (schema.org: intact only — OOPS! does not read schema:domainIncludes)
  SHACL    schema.org: one instance of an attached class using the property, validated
           with schema.org's published shapes; detection = the verdict changes

Raw OOPS! replies are kept under benchmark/oops/ and replayed on a re-run.
"""
import json
import sys
import time
from pathlib import Path

import rdflib
from rdflib import RDFS, URIRef

sys.path.insert(0, str(Path(__file__).resolve().parent))
import baseline_tools as bt  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "records/work7/stage2/benchmark"
SDO_DI = URIRef("https://schema.org/domainIncludes")
FILES = {"schemaorg": bt.VOCABS["schemaorg"], "provo": bt.VOCABS["provo"],
         "org": bt.VOCABS["org"], "odrl": bt.VOCABS["odrl"]}


def load(p):
    rel, fmt, _ = FILES[p]
    return rdflib.Graph().parse(bt.EXT / rel, format=fmt)


def attached_classes(g, p, iri):
    pred = SDO_DI if p == "schemaorg" else RDFS.domain
    out = set()
    for o in g.objects(URIRef(iri), pred):
        if isinstance(o, URIRef):
            out.add(str(o))
        else:  # owl:unionOf list
            for lst in g.objects(o, rdflib.OWL.unionOf):
                out.update(str(x) for x in rdflib.collection.Collection(g, lst))
    return out


def mutate(g, p, iri):
    pred = SDO_DI if p == "schemaorg" else RDFS.domain
    m = rdflib.Graph() + g
    for t in list(m.triples((URIRef(iri), pred, None))):
        m.remove(t)
    return m


def oops(p, tag, g):
    f = OUT / "oops" / f"{p}_{tag}.xml"
    if f.exists():
        raw = f.read_text()
        res = bt.parse_oops(p, raw)
    else:
        res, raw = bt.oops_check(p, "", g)
        f.write_text(raw)
        time.sleep(5)
    return {(x["code"], tuple(sorted(x["elements"]))) for x in res["pitfalls"]}, res["status"]


def shacl(cls_iri, prop_local):
    import pyshacl
    shapes = rdflib.Graph().parse(bt.EXT / "schemaorg/schemaorg-shapes.shacl", format="turtle")
    data = rdflib.Graph()
    s = URIRef("http://example.org/step1")
    sdo = "http://schema.org/"          # the namespace the published shapes use
    data.add((s, rdflib.RDF.type, URIRef(sdo + cls_iri.rsplit("/", 1)[-1])))
    data.add((s, URIRef(sdo + prop_local), URIRef("http://example.org/filler")))
    conforms, _, _ = pyshacl.validate(data, shacl_graph=shapes, inference="none")
    return bool(conforms)


def main():
    (OUT / "oops").mkdir(parents=True, exist_ok=True)
    rows = [l.rstrip("\n").split("\t") for l in open(OUT / "seeded.tsv")][1:]
    graphs = {p: load(p) for p in FILES}
    intact_owl = {p: bt.owl_check(p, graphs[p]) for p in FILES}
    intact_oops = {p: oops(p, "intact", graphs[p]) for p in ("provo", "org", "odrl")}
    out = []
    for p, local, iri, ne, nn, tp in rows:
        g = graphs[p]
        classes = attached_classes(g, p, iri)
        m = mutate(g, p, iri)
        o = bt.owl_check(p, m)
        owl_det = (o["status"] != intact_owl[p]["status"]
                   or sorted(o["unsatisfiable"]) != sorted(intact_owl[p]["unsatisfiable"]))
        oops_det, oops_names = "n/a", ""
        if p in intact_oops:
            found, status = oops(p, local, m)
            new = found - intact_oops[p][0]
            names = [f"{c}:{','.join(e)}" for c, e in sorted(new)
                     if any(iri == x or x in classes for x in e)]
            oops_det, oops_names = (bool(names), "; ".join(names)) if status == "ok" else (f"not_run:{status}", "")
        sh_det = "n/a"
        if p == "schemaorg":
            c = sorted(classes)[0]
            # The published shapes and the instance data are the same before and after the
            # vocabulary mutation, so the verdict cannot change: recorded, with the verdict.
            sh_det = f"False (conforms={shacl(c, local)})"
        out.append((p, local, ne, tp, owl_det, oops_det, oops_names, sh_det))
        print(p, local, "owl", owl_det, "oops", oops_det, oops_names[:80], "shacl", sh_det, flush=True)
    with open(OUT / "tools.tsv", "w") as f:
        f.write("profile\tproperty\texpected_gaps\tsempl_found\thermit_detects\toops_detects\toops_new_findings\tshacl_detects\n")
        for r in out:
            f.write("\t".join(str(x) for x in r) + "\n")


if __name__ == "__main__":
    main()
