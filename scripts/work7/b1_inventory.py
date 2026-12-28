"""Work 7 B1 — the mechanical inventory of terms (claim-spec "Inventory").

    uv run --no-project --with rdflib==7.1.4 python scripts/work7/b1_inventory.py

Writes records/work7/b1/inventory.tsv (concepts) and odrl_verbs.tsv (ODRL's named
individuals, counted separately as verbs). Deterministic: rows sorted.
"""
from pathlib import Path

import rdflib
from rdflib import OWL, RDF, RDFS, Namespace, URIRef

ROOT = Path(__file__).resolve().parents[2]
EXT = ROOT / "data/external"
OUT = ROOT / "records/work7/b1"
SDO = Namespace("https://schema.org/")
SKOS = Namespace("http://www.w3.org/2004/02/skos/core#")
DCT = Namespace("http://purl.org/dc/terms/")
PROV = Namespace("http://www.w3.org/ns/prov#")

OWN = {  # vocab: (file, format, namespace)
    "provo": ("prov-o/prov-o.ttl", "turtle", "http://www.w3.org/ns/prov#"),
    "org": ("w3c-org/org.ttl", "turtle", "http://www.w3.org/ns/org#"),
    "odrl": ("odrl/ODRL22.ttl", "turtle", "http://www.w3.org/ns/odrl/2/"),
    "pplan": ("p-plan/p-plan.owl", "xml", "http://purl.org/net/p-plan#"),
}
CLASS_T = {OWL.Class, RDFS.Class}
PROP_T = {RDF.Property, OWL.ObjectProperty, OWL.DatatypeProperty, OWL.AnnotationProperty,
          OWL.FunctionalProperty, OWL.TransitiveProperty, OWL.SymmetricProperty,
          OWL.InverseFunctionalProperty}


def text(g, s):
    for p in (RDFS.comment, SKOS.definition, DCT.description, PROV.definition, PROV.editorsDefinition):
        for o in g.objects(s, p):
            if getattr(o, "language", None) in (None, "en"):
                return " ".join(str(o).split())[:400]
    return ""


def label(g, s):
    for o in g.objects(s, RDFS.label):
        if getattr(o, "language", None) in (None, "en"):
            return str(o)
    return ""


def local(i, ns):
    return str(i)[len(ns):]


def ranges(g, s, how):
    vals = list(g.objects(s, how))
    return ",".join(sorted(str(v).rsplit("/", 1)[-1].rsplit("#", 1)[-1] for v in vals
                           if isinstance(v, URIRef)))


def schemaorg():
    g = rdflib.Graph().parse(EXT / "schemaorg/schemaorg-current-https.ttl", format="turtle")
    acts = set(g.transitive_subjects(RDFS.subClassOf, SDO.Action))
    rows = [("schemaorg", local(c, str(SDO)), "class", label(g, c), "", "", text(g, c)) for c in acts]
    props = {p for a in acts for p in g.subjects(SDO.domainIncludes, a)}
    for p in props:
        dom = ",".join(sorted(local(d, str(SDO)) for d in g.objects(p, SDO.domainIncludes) if d in acts))
        rows.append(("schemaorg", local(p, str(SDO)), "property", label(g, p), dom,
                     ranges(g, p, SDO.rangeIncludes), text(g, p)))
    for m in g.subjects(RDF.type, SDO.ActionStatusType):
        rows.append(("schemaorg", local(m, str(SDO)), "status", label(g, m), "", "", text(g, m)))
    return rows


def own_ns(name):
    f, fmt, ns = OWN[name]
    g = rdflib.Graph().parse(EXT / f, format=fmt)
    rows, verbs = [], []
    for s in set(g.subjects(RDF.type, None)):
        if not (isinstance(s, URIRef) and str(s).startswith(ns)) or str(s) == ns:
            continue
        ts = set(g.objects(s, RDF.type))
        if ts & CLASS_T:
            kind = "class"
        elif ts & PROP_T:
            kind = "property"
        else:
            verbs.append((name, local(s, ns), ",".join(sorted(local(t, ns) if str(t).startswith(ns)
                                                              else str(t).rsplit("#", 1)[-1] for t in ts)),
                          label(g, s), text(g, s)))
            continue
        rows.append((name, local(s, ns), kind, label(g, s), ranges(g, s, RDFS.domain),
                     ranges(g, s, RDFS.range), text(g, s)))
    return rows, verbs


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    rows, verbs = schemaorg(), []
    for n in OWN:
        r, v = own_ns(n)
        rows += r
        verbs += v
    clean = lambda x: str(x).replace("\t", " ").replace("\n", " ")
    with open(OUT / "inventory.tsv", "w") as f:
        f.write("vocab\tterm\tkind\tlabel\tdomain\trange\tdefinition\n")
        for r in sorted(set(rows)):
            f.write("\t".join(clean(x) for x in r) + "\n")
    with open(OUT / "odrl_verbs.tsv", "w") as f:
        f.write("vocab\tterm\ttypes\tlabel\tdefinition\n")
        for r in sorted(set(verbs)):
            f.write("\t".join(clean(x) for x in r) + "\n")
    from collections import Counter
    c = Counter((r[0], r[2]) for r in set(rows))
    for k in sorted(c):
        print(*k, c[k])
    print("individuals (not concepts):", Counter(v[0] for v in set(verbs)))


if __name__ == "__main__":
    main()
