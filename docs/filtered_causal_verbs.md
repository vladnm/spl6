# Filtered Causal Verbs for Business/Industry/Science/Software Development

## Analysis of WordNet Causal Verbs

### **KEEP - Highly Relevant for Business Processes:**

**Core Business Actions:**

- approve → authenticate, authorize
- evaluate → assess, examine
- execute → perform, implement
- apply → use, utilize
- develop → grow, improve
- complete → finish
- start → begin, commence
- cancel → postpone, schedule
- transfer → move, send
- acquire → learn, gain
- deliver → provide, supply
- control → manage
- determine → decide
- create → generate, produce
- modify → change, alter
- analyze → examine, study
- organize → coordinate, structure
- secure → protect, ensure
- distribute → spread, share
- collect → gather, assemble
- verify → validate, authenticate
- classify → categorize, sort
- integrate → combine, merge
- transform → convert, change
- establish → set up, create
- monitor → observe, track
- process → handle, execute
- maintain → preserve, sustain
- optimize → improve, enhance

**Software Development Specific:**

- compile → build
- debug → fix, resolve
- deploy → release, publish
- test → verify, validate
- integrate → merge, combine
- configure → setup, customize
- install → setup, deploy
- update → upgrade, refresh
- backup → save, preserve
- restore → recover, retrieve
- document → record, describe
- version → track, manage
- branch → divide, separate
- merge → combine, integrate
- commit → save, record
- rollback → revert, undo

### **REMOVE - Not Relevant for Business Processes:**

**Physical/Biological Actions:**

- abort → conceive, acclaim → approve, acerbate → resent, acquit → evaluate
- eat, drink, sleep, breathe, digest, chew, swallow
- physical movement verbs without business relevance
- body part references (paw, finger when meaning touch)
- medical/biological terms

**Overly Specific/Rare Actions:**

- burglarise, burglarize, burgle → break
- Machine gun → hit, tar-and-feather → cover
- parachute → fall, levitate → rise

**Personal/Emotional Actions Not Business-Relevant:**

- resent, grudge, sulk, pout, brood
- love, hate, fear, joy (unless in context of customer satisfaction)

**Archaic/Uncommon Terms:**

- betwixt, betimes, assoil, chaperon (unless relevant to business mentoring)

## Recommended Action Patterns to Add

### High Priority (Weight 0.8-0.9)

- `schedule` → `execute` (0.85)
- `plan` → `execute` (0.8)  
- `configure` → `deploy` (0.85)
- `build` → `test` (0.9)
- `integrate` → `test` (0.85)
- `backup` → `restore` (0.9)
- `document` → `review` (0.8)
- `version` → `deploy` (0.8)

### Medium Priority (Weight 0.6-0.7)

- `research` → `design` (0.7)
- `prototype` → `test` (0.7)
- `negotiate` → `approve` (0.65)
- `estimate` → `plan` (0.6)
- `monitor` → `analyze` (0.7)
- `optimize` → `deploy` (0.65)

### Lower Priority (Weight 0.4-0.5)

- `brainstorm` → `design` (0.5)
- `archive` → `document` (0.4)
- `maintain` → `update` (0.5)
