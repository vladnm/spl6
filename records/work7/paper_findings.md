# Work 7: findings ledger for the companion paper (O-2, O-5 input)

Compiled 2026-11-16 from the records named in each row. Every number is quoted from its
record; re-check the record before citing. Public vocabularies only: no result from private
or confidential schemas is used here.

## Track A: SEMPL's process semantics check public vocabularies

| # | Finding | Record |
|---|---|---|
| A1 | **The authorisation gap.** No step class can name the decision that authorised it (strict: 16 accounting steps), in schema.org, ORG, and in DPV (S2-6). PROV-O and P-Plan close it in lenient mode only, through `prov:Delegation` (S2-1): **this corrects Paper 5 §4.5**, where the gap survived the lenient reading only in schema.org and ORG. DPV closes it in lenient mode through `hasLegalBasis` (a justification, not the decision). | `stage2/s2_1_s2_2.md`, `stage2/s2_6_dpv.md` |
| A2 | **The hand-over gap** (strict: recipient 149, sender 96) in PROV-O, P-Plan and ODRL. | `stage2/s2_1_s2_2.md` |
| A3 | **The negative control.** ODRL has 0 authorisation gaps. This depends on one mapping cell: `odrl:assigner`, the issuer of the rule, read as the authorising party. Under every validated model mapping (S2-8) the control reads 16 gaps. Human decision: keep the reading, and state the dependency. | `stage2/mappings/notes.md` |
| A4 | **The verified cure.** One property per (class, role) closes exactly its gaps, nothing else moves, the second route agrees, and the graph is byte-identical afterwards: 18 of 18 (S2-3), and DPV 1 of 1. | `stage2/s2_3_cure.tsv`, `stage2/s2_6_dpv.md` |
| A5 | **Outcome-space expressibility (the second detector family).** schema.org cannot state 4 alternative outcomes strictly, PROV-O and P-Plan all 16 strictly; generic failure closes these in lenient mode. ORG cannot state all 16, and ODRL 14, in either mode. | `stage2/s2_4_outcomes.md` |
| A6 | **The baseline tools.** On 15 seeded removals: SEMPL 15/15 (3,560 step-gaps, precision 1.0), HermiT 0/15, SHACL 0/6, OOPS! 9/9 on the OWL vocabularies (P11 reports the symptom, "missing domain"; **the prediction of 0 failed**). OOPS! reports none of the natural gaps. | `stage2/benchmark/results.md` |
| A7 | **The LLM reviewer.** It found 2, and partly 2, of SEMPL's 9 natural gaps; of its 76 claims, 50 were true, 18 partly true and 8 false. It raises requirement kinds SEMPL does not derive (amount, identifier, segregation of duties, threshold): see O-6. The two are complementary. | `stage2/benchmark/` |
| A8 | **Model-proposed mappings, validated by semantic checks (S2-8, revised once).** 113 of 216 cells agree with the hand mapping. After the revision, 32 of 216 proposals are rejected, all of them differing from the hand mapping. The headlines survive for schema.org, PROV-O, P-Plan and ORG. The PROV-O agent-property stretch for recipient and sender was caught by V6 in all 3 runs. DPV addendum: headline 16/0, coverage short (no class for approve, authorize or activate). | `stage2/mappings/notes.md` |
| A9 | **The hand-over grade hypothesis (S2-7): rejected (C).** PROV-O, P-Plan and ODRL state **no** custody grade, so their gap is "no custody scale", not a missing middle grade. DPV names both hand-over roles with no custody state: **roles and grades are separable** (human decision). Sensitivity: under the model's labels, B. | `stage2/s2_7_grades/notes.md` |
| A10 | **Execution status (O-2).** An occurrence status (pending, not started, aborted, failed) is a vocabulary finding, not an L3 addition. B1b rejected it for L3: an exact magnet share of 0 of 652 absorbed outcomes, and yield 0 (24 by an exploratory stem match). | `b1b/results.md` |
| A11 | **Gate (i).** A systematic search (OpenAlex; DBLP was blocked) found no method doing mechanical, process-derived requirement derivation over an existing vocabulary. Credits to carry: representational analysis, Themis, the 2026 mutation-testing paper, OntoExtend; Martynov and Hardzei (the direction note). | `stage2/search/` |

## Track B: declarations check and extend SEMPL's own L3

| # | Finding | Record |
|---|---|---|
| B1 | **The reverse audit.** Two convergent candidates: delegation (adopted as `no_principal`, with `acts_for/4` and `natural_process/1`) and execution status (rejected, A10). Author against LLM classifier: κ 0.614 (corrected re-run). | `b1/`, `b1b/` |
| B2 | **Slot types (S1).** Nine rules T1–T9, seeded 313/313 recall and precision. The intact library went from 172 findings to 0 through approved revisions, defect fixes, a declared result-name convention, and `celestial_body`. | `b2/` |
| B3 | **Every branch arm (O-1).** On 24 previously unchecked arm steps: seeded 41/41 (the primary-path checker 0/41). 3 findings: one undeclared entity, and `terminate`, declared `process_control` (human decision). | `o1/notes.md` |
| B4 | **Terminal arms (O-7).** The D1 dependency check found 2 impossible paths in `clinical_trials`. Both arms were declared terminal (human decision); D1 is now 0. Seeds 2/2 (thin). | `o7/notes.md` |

## Work 6 declarative tasks (built in Work 7's Track B)

| # | Finding | Record |
|---|---|---|
| W1 | **S4, three-valued registry reading.** 35 of 40 wrapped sites never read an unknown subject as false on the benchmark. Genuine cases are custody-before-use on an unregistered verb: fixed in `declarative_core`, a proposal for `ordering.pl`. | `../work6/s4/notes.md` |
| W2 | **S2, goal operators.** The controller's 16 outcomes are byte-identical after the refactor. Seeded: 7/7 with operators, 1/6 with `replace_expected` alone. `open_slot` coincides with `replace_expected` on single-conclusion methods. | `../work6/s2/notes.md` |
| W3 | **S5, repair as a goal.** The CLP order breaks 0 constraints (the repair breaks 5/28/368/116/175). The **combined** orderer (constraints hard, the repair's order as tie-break) has 16,172 inversions against the repair's 20,836: better on 28 processes, worse on 2. Measured, not adopted (Work 5 §13.1). | `../work6/s5/notes.md` |
| W4 | **S3, verb-pattern relations: negative.** No help on `engine_source`, worse on `engine_execution`; the no-harm check fails (19,824 pairs reversed). Type-level verb relations do not order steps; object-level constraints do. | `../work6/s3/notes.md` |

## Limits to state

- **The hand mapping is the main threat.** S2-8 bounds it, but the ODRL control and the DPV
  approval acts depend on one hand-mapped cell each.
- **Stem rules are crude.** S2-4 and S2-7 rely on them; S2-7 adds a frozen-label sense check
  and κ.
- **Two seeded sets are thin:** O-7 has 2 seeds, and the S2-7 seeded removals are only 20.
- **Six runs had design bugs in the measurement itself.** They were found and recorded rather
  than hidden:
  - the S2-3 cure naming;
  - the S2-8 truncation and the double count;
  - S4 runs 1, 2 and 5;
  - S5 run 1;
  - the O-7 seeds.
