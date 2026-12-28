# B2 result and triage (2026-11-11)

## The seeded benchmark: the acceptance test

`benchmark.md`: **recall 322/322 and precision 322/322**, on the first run, over all
eligible (process, rule) pairs. 20 pairs had no eligible step. They are listed per rule;
for example, a process with no person has none for T3. **Acceptance met.**

## The intact library: 172 findings, triaged by the author

The rules were designed after probing the library, so this run is not blind (see the
claim-spec). The categories:

- **(a)** a defect in a process's declarations;
- **(b)** a convention the slot declarations must state;
- **(c)** a wrong rule, i.e. a false alarm.

The human confirms the triage. No library file was changed.

| Rule | Findings | Triage | Reading |
|---|---|---|---|
| T7 class in taxonomy | 4 | **(b)** | `aristarchus_heliocentric` declares `celestial_body` (earth, moon, sun, stars), a class that is not in L3's agent-class taxonomy. **One root cause for 33 findings:** these 4, T2 (14: celestial bodies as actors), T5 (11: earth as the counterpart of a movement) and T9 (4: first use by `occupy`). Proposal: declare a natural-body class in L3 (`agent_class_type`), or record that the astronomy process is outside the agent taxonomy. A human decision |
| T2 actor can act | 14 | (b), via T7 | as above |
| T5 movement counterpart | 12 | 11 (b), via T7; 1 **(b)** | `engine_maintenance:em6` uses `at(ontology_file, registry_stage)`: the engine self-models put an *object* at a stage, not a party at a location. Proposal: T5 also accepts `at(Object, Stage)` |
| T3 tool is instrument | 6 | **(a), proposed** | `clinical_trials`: the organisation `pharmacy` is the tool of 4 dispensing steps. `windows`: the person `store_clerk` is the tool of 2 steps. Each reads as a party in the tool slot, so the counterpart or a system is the likely intent |
| T6 entity typed | 48 | **(a)** | Missing `process_entity` declarations: engine self-models (discovery_process 7, engine_execution 13, engine_maintenance 8, engine_source 1), product_recall 15, procure_to_pay 1 (`procurement_system`), sales, shuffle_test and windows 1 each. The engine self-models' components are the K3 lesson again (Phase XX): an undeclared class blinds agent-level methods |
| T8 result names object | 67 | **(b) or (a), human decision** | Only four older, pre-accounting processes: windows 30, rna_transport 13, antibiotic_resistance 12, clinical_trials 12. The 20 accounting processes have none. Some are short forms (`dvd` for `vista_dvd`); others name a state of a related entity (`site_a:enrolled` on an enrolment record). Either a declared convention ("the result may name a related entity") or a naming defect |
| T9 produced before used | 21 | **15 (c)**, 2 (a), 4 (b) via T7 | see below |

### T9: the rule is partly wrong

**15 false alarms (c).** The rule's first-use verbs were taken from the CNL fundamentals
only: creation, receiving movement and perception.

- **7 of them.** The engine's own lifecycle layer (`object_lifecycle_pattern/3`) declares
  `detect`, `sort`, `test` and `integrate` as **creations**. Affected steps:
  - clinical_trials ct24;
  - discovery_process dp4;
  - engine_execution ee3 and ee7;
  - engine_maintenance em1, em5 and em7.
- **8 more.** The library convention, recorded in the SEMPL skill notes, is that
  source-direction movements (`transfer`, `send`) also produce objects. Affected steps:
  - sales sr1, sr35 and sr38 (sr38 is `notify`, also a source movement);
  - the same three in shuffle_test;
  - windows wrn1 and wrn26.

**2 genuine findings (a).**

- `incident_management:im65` introduces `closed_incident_record` by `record`.
- `rna_transport:rn20` introduces `selected_mirna` by `select`.

Neither verb produces, in either layer. This is the documented trap: a new object
introduced by a neutral verb triggers phantom bridges. It should be authored as
`generate`.

**4 via T7** (`occupy` in the astronomy process).

**Proposed T9 revision** (not applied; it is an L3 declaration and goes through the
human gate). `first_use_verb/1` would also accept:

- `object_lifecycle_pattern(V, creation, _)`;
- source-direction movements.

That removes the 15 (c) findings by construction, and the seeded benchmark must be
re-run after the change.

**Side observation, for the registry hygiene audit.** `detect`, `sort`, `test` and
`integrate` are `info_processing` in `cnl_ontology:verb_pattern/2` but creations in
`object_lifecycle_pattern/3`. The two layers answer different questions (kind of action
versus effect on the object), so this is not necessarily drift. A slot type that uses one
of them must say which.

## Summary

| Category | Findings | Share |
|---|---|---|
| (a) defects in process declarations | 56 (T6 48 + T3 6 + T9 2) | 33% |
| (a) or (b), human decision | 67 (T8) | 39% |
| (b) conventions to declare | 34 (the celestial-body root cause 33, `at(Object, Stage)` 1) | 20% |
| (c) false alarms | 15 (T9 only) | 9% |
| **Total** | **172** | |

On the intact library, **8 of the 9 rules raise no false alarm**. T9 needs the revision
above.
