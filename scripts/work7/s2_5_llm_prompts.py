"""Work 7 S2-5 — prompts for the language-model reviewer baseline (one per vocabulary).

    python3 scripts/work7/s2_5_llm_prompts.py

The prompt gives the vocabulary's terms (the B1 inventory: for schema.org the Action
subtree) and the 20 accounting processes in plain text, and asks what the processes need
to state that the vocabulary cannot. It does not name roles, gaps or SEMPL's findings.
"""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "records/work7/stage2/benchmark/llm"
NAMES = {"schemaorg": "schema.org (its Action types, their properties and ActionStatusType)",
         "provo": "W3C PROV-O", "org": "W3C Organization Ontology (ORG)", "odrl": "W3C ODRL 2.2",
         "pplan": "P-Plan (which extends PROV-O: a p-plan:Activity is a prov:Activity, so PROV-O's terms below also apply)"}
TASK = """You are an experienced ontology engineer reviewing whether a published vocabulary is fit
to describe a set of business processes.

Below are (1) the terms of the vocabulary {name}, each as kind, name, domain, range and
definition, and (2) twenty accounting processes, each step written as
"id: actor verb object (tool; counterpart or input) -> result".

Task: identify what these processes need to state about their steps that this vocabulary
CANNOT express with its own terms (no extensions, no free text, no external
vocabularies). Consider what an auditor would need to record about each step. List at
most 15 findings, most important first, one per line, in the form:
<what cannot be expressed><TAB><two or three example step ids><TAB><why the vocabulary's terms do not cover it>
Then a line containing only END.

(1) VOCABULARY TERMS
{terms}

(2) PROCESSES
{steps}
"""


def main():
    inv = [l.rstrip("\n").split("\t") for l in open(ROOT / "records/work7/b1/inventory.tsv")][1:]
    steps = (OUT / "steps.txt").read_text()
    for v in NAMES:
        vs = [v] + (["provo"] if v == "pplan" else [])
        terms = "\n".join(f"{r[2]}\t{r[1]}\t{r[4]}\t{r[5]}\t{r[6][:200]}" for r in inv if r[0] in vs)
        (OUT / f"prompt_{v}.txt").write_text(TASK.format(name=NAMES[v], terms=terms, steps=steps))
        print(v, len(terms.splitlines()), "terms")


if __name__ == "__main__":
    main()
