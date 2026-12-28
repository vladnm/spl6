"""Work 7 S2-8 DPV addendum: the DPV term inventory for the mapping prompt.

    uv run --no-project --with rdflib==7.1.4 python -I scripts/work7/s2_8_dpv_inventory.py

Same columns as records/work7/b1/inventory.tsv (vocab, term, kind, label, domain, range,
definition): dpv:Processing and its subclasses, and every DPV object or datatype property.
"""
from pathlib import Path

import rdflib
from rdflib import OWL, RDF, RDFS, URIRef

ROOT = Path(__file__).resolve().parents[2]
D = "https://w3id.org/dpv/owl#"
DI, RI = URIRef("https://schema.org/domainIncludes"), URIRef("https://schema.org/rangeIncludes")
SKOS_DEF, SKOS_LABEL = URIRef("http://www.w3.org/2004/02/skos/core#definition"), URIRef("http://www.w3.org/2004/02/skos/core#prefLabel")


def local(x):
    return str(x)[len(D):] if str(x).startswith(D) else str(x).rsplit("/", 1)[-1]


def text(g, s, p):
    v = next(iter(g.objects(s, p)), None)
    return " ".join(str(v).split()) if v is not None else ""


def main():
    g = rdflib.Graph().parse(ROOT / "data/external/dpv/dpv-owl.ttl", format="turtle")
    proc = URIRef(D + "Processing")
    classes = {proc} | set(g.transitive_subjects(RDFS.subClassOf, proc))
    rows = []
    for c in sorted(classes, key=str):
        rows.append(("dpv", local(c), "class", text(g, c, SKOS_LABEL), "", "", text(g, c, SKOS_DEF)))
    props = set(g.subjects(RDF.type, OWL.ObjectProperty)) | set(g.subjects(RDF.type, OWL.DatatypeProperty))
    for p in sorted((p for p in props if str(p).startswith(D)), key=str):
        dom = ",".join(sorted(local(x) for x in g.objects(p, DI)))
        rng = ",".join(sorted(local(x) for x in g.objects(p, RI)))
        rows.append(("dpv", local(p), "property", text(g, p, SKOS_LABEL), dom, rng, text(g, p, SKOS_DEF)))
    out = ROOT / "records/work7/stage2/mappings/dpv_inventory.tsv"
    with open(out, "w") as f:
        f.write("vocab\tterm\tkind\tlabel\tdomain\trange\tdefinition\n")
        for r in rows:
            f.write("\t".join(r) + "\n")
    print(len(rows), "terms:", sum(r[2] == "class" for r in rows), "classes")


if __name__ == "__main__":
    main()
