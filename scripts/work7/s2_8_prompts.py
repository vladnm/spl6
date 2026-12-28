"""Work 7 S2-8 — prompts for the model-proposed mappings (one per profile).

    python3 scripts/work7/s2_8_prompts.py

Pre-registered in docs/sempl_next_steps.md, "Work 7 step 4", S2-8. The prompt gives the
vocabulary's terms (the B1 inventory, as in S2-5) and plain definitions of the verbs (their
L3 fundamental and direction) and of the roles (the custody audit's own definitions). It
does NOT give the hand-written mapping, any gap count, or SEMPL's findings.
"""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "records/work7/stage2/mappings"
NAMES = {"schemaorg": "schema.org (its Action types and their properties)",
         "provo": "W3C PROV-O", "org": "W3C Organization Ontology (ORG)", "odrl": "W3C ODRL 2.2",
         "pplan": "P-Plan (which extends PROV-O: PROV-O's terms below also apply)",
         # S2-8 DPV addendum (2026-11-15): its terms come from mappings/dpv_inventory.tsv
         "dpv": "W3C DPVCG Data Privacy Vocabulary (DPV) 2.3 (its Processing types and its properties)"}

# L3: cnl_ontology:verb_pattern/2 and movement_direction/2, in plain words
VERBS = [
    ("generate", "creation: the actor makes a new object (the step's result)"),
    ("send", "movement, outbound: the actor hands an object over to another party"),
    ("receive", "movement, inbound: the actor takes in an object another party handed over"),
    ("compare", "information processing: the actor inspects an object against a reference object"),
    ("review", "information processing: the actor forms a judgement of work another party handed in"),
    ("approve", "decision gate: the actor decides to approve an object another party prepared"),
    ("authorize", "decision gate: the actor grants authority for an object"),
    ("activate", "process control: the actor puts an object into operation"),
]
# ontology_custody_audit.pl header, in plain words
ROLES = [
    ("agent", "who performs the step"),
    ("object", "the thing the step acts on"),
    ("result", "the thing a creation step makes"),
    ("instrument", "the tool the step is performed with, when it is not the actor"),
    ("recipient", "the party an object is handed over to; the party whose work a decision or a review is about"),
    ("sender", "the party an object was handed over from"),
    ("input", "the existing object a creation is made from"),
    ("reference", "the object another object is compared against"),
    ("authorization", "for a thing made from an input that another actor approved earlier: the link from the made thing to that approving decision or to its maker"),
]
ORG_ROLES = [
    ("membership", "an acting party can be placed in the organisation (it is a member of an organisational unit)"),
    ("post", "an acting party holds a position in the organisation"),
    ("reporting_line", "the party who decides and the party whose prepared work is decided on stand in a reporting relation"),
    ("decision_authority", "the party who decides has the authority to decide on that kind of matter"),
]

STEP_TASK = """You are an experienced ontology engineer. A process engine describes each step of a
business process by a verb and by the roles the step's participants play. You are asked to
map them onto the published vocabulary {name}, using ONLY the terms listed below
(no extensions, no other vocabularies).

(1) For each verb, name the ONE class of the vocabulary that a step with this verb would be
an instance of, or NONE if no class fits.
(2) For each role, name the properties of the vocabulary that would state the role's filler
on such a step (one or more, comma-separated), or NONE if no property states it.

VERBS
{verbs}

ROLES
{roles}

Answer with exactly one line per verb and per role, using the term names exactly as listed,
and nothing else:
CLASS<TAB><verb><TAB><ClassName or NONE>
ROLE<TAB><role><TAB><property names, comma-separated, or NONE>
Then a line containing only END.

VOCABULARY TERMS (kind, name, domain, range, definition)
{terms}
"""

ORG_TASK = """You are an experienced ontology engineer. A process engine knows, for each business
process, which parties act and which decisions one party takes on work another party
prepared. You are asked to map what it needs to state about the parties onto the published
vocabulary {name}, using ONLY the terms listed below (no extensions, no other vocabularies).

For each requirement, name the properties of the vocabulary that would state it (one or
more, comma-separated), or NONE if no property states it.

REQUIREMENTS
{roles}

Answer with exactly one line per requirement, using the term names exactly as listed, and
nothing else:
ROLE<TAB><requirement><TAB><property names, comma-separated, or NONE>
Then a line containing only END.

VOCABULARY TERMS (kind, name, domain, range, definition)
{terms}
"""


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    inv = [l.rstrip("\n").split("\t") for l in open(ROOT / "records/work7/b1/inventory.tsv")][1:]
    inv += [l.rstrip("\n").split("\t") for l in open(OUT / "dpv_inventory.tsv")][1:]
    for v in NAMES:
        vs = [v] + (["provo"] if v == "pplan" else [])
        terms = "\n".join(f"{r[2]}\t{r[1]}\t{r[4]}\t{r[5]}\t{r[6][:200]}" for r in inv if r[0] in vs)
        if v == "org":
            roles = "\n".join(f"{n}: {d}" for n, d in ORG_ROLES)
            text = ORG_TASK.format(name=NAMES[v], roles=roles, terms=terms)
        else:
            verbs = "\n".join(f"{n}: {d}" for n, d in VERBS)
            roles = "\n".join(f"{n}: {d}" for n, d in ROLES)
            text = STEP_TASK.format(name=NAMES[v], verbs=verbs, roles=roles, terms=terms)
        (OUT / f"prompt_{v}.txt").write_text(text)
        print(v, len(terms.splitlines()), "terms")


if __name__ == "__main__":
    main()
