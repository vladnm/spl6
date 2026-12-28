# B1b — reading and decision proposal (2026-11-11)

The pre-registration is in `docs/sempl_next_steps.md`, "Work 7 step 3". The generated
numbers are in `results.md`. Everything ran in a sandbox: `acts_for/3` exists only in the
script, and seeded variants go through `control_audit`'s action override.

## Delegation (as `no_principal`): meets the adoption conditions; for the human gate

| Condition | Result |
|---|---|
| natural yield ≥ 1 | **9** automated decisions with no accountable principal, in 8 processes; second route agrees on all 38 |
| seeded recall and precision 1.0 | **18/18**: the seeded finding appears, and nothing else in its family |
| the cure closes it | **18/18** |
| magnet: existing findings unchanged | **identical**: authority family over 38 processes and 4 classes, with and without the declarations |
| human approval | pending |

**The prediction "at least 1 in the accounting suite" failed.** None of the 9 is in the 20
accounting processes; every accounting decision is made by a person. The 9 are:

- **3 payment-gateway approvals** (sales, shuffle_test, windows wrn24), plus 2 payment-
  gateway authentications (fraud_detection, windows wrn23). These are real fitness
  findings: an automated payment approval with no declared party answerable for it.
- **2 in SEMPL's own self-models:**
  - `discovery_process:dp7`, where the revision gate approves a problem definition;
  - `engine_maintenance:em5g`, where registry hygiene approves an amendment.

  SEMPL's governance says adoption is the human's decision. **The self-model does not
  say whom the automated gate acts for.** That is a gap in SEMPL's description of
  itself, and it should be declared (the human as principal).
- **2 in biological processes** (antibiotic_resistance an21, rna_transport rn21). Here
  "accountable principal" does not apply: a natural selection has no principal. These
  are false alarms of the concept, not of the code. If adopted, the requirement should
  apply only to agents of a social or organisational kind. The one finding that
  survives the trial cure is antibiotic_resistance, which has no person or
  organisation to name.

**A criterion that failed as specified.** The claim-spec required the authority family to
be unchanged under each seed. In 8 of 18 seeds it moved: giving a decision to a system
that never held the object correctly adds a `no_custody` finding. This is a consequence
of the seeding operator, which changes custody, not of the extension. The extension's own
magnet check (the declarations against no declarations) is identical. Recorded as a flaw
in the claim-spec's seed design.

**Proposal for the gate.**

- Adopt `acts_for/3` and the `no_principal` kind, restricted to non-natural processes.
- Declare principals for the 5 commercial findings and the 2 self-model findings: 7
  library additions, each needing the human's choice of principal.

## Execution status: rejected, as predicted

- **Exact match.** 0 of the 652 absorbed outcomes carry exactly one of the L3 outcome
  states an occurrence status would absorb (`pending`, `not_started`, `aborted`,
  `failed`, `not_completed`). The pre-registered magnet share is 0.
- **Exploratory, by stem:** 24 of 652 (3.7%). Examples: `delayed`, `held_for_review`,
  `pending_approval`, `approval_timeout`, `request_expired`.
- **Yield: 0.** No step finding needs an occurrence status that the outcome space cannot
  express. SEMPL models processes, not executions. The statuses it would add are
  already outcome states, and the language-model outcomes name them in their own,
  domain-specific way.
- **Decision (pre-registered rule): rejected.** The recorded reason is "L3 already says
  it through the outcome space; the gap is one of vocabularies, not of SEMPL". It
  remains a Track A finding: schema.org can say it, while PROV-O and ORG cannot
  (S2-4).
- **Caveat.** The first computation reported 652/652, because a yall lambda copied the
  state list. That is the documented trap; it was fixed with a named helper before this
  reading.

## Adopted (human decision 2026-11-12)

- **Declarations.** `data/delegation.pl` holds `acts_for/4` (Domain, Delegate, Principal,
  Fundamental) and `natural_process/1`.
  - The natural processes are antibiotic_resistance, rna_transport and
    aristarchus_heliocentric.
  - The domain argument is a change from the claim-spec's `acts_for/3`: the same delegate
    (`payment_gateway`) appears in several processes with different principals.
- **The check.** `custody_families:principal_gaps/2` adds the third kind of custody
  without authority, `no_principal`. It is tested in `tests/test_principal_gaps.pl`.
- **Principals.** Six declarations cover the seven non-natural findings.

  | Process | Delegate | Principal |
  |---|---|---|
  | sales, shuffle_test, windows | payment_gateway | retail_store |
  | fraud_detection | payment_gateway | issuer_bank (it checks credentials for the issuer) |
  | engine_maintenance | registry_hygiene | reviewer |
  | discovery_process | revision_gate | **system_owner**, a new entity |

- **Why `system_owner` and not a reviewer.** The self-model's own note says, deliberately,
  that no human reviews an adoption before it happens in the current build. The principal
  is therefore the person who *answers* for the gate, not a reviewer in the loop.
  Declaring a reviewer would have contradicted the self-model.
- **Remaining natural `no_principal` findings: 0.**
