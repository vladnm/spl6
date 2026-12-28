% adoption_log.pl — every governed change adopted into the LIVE model, in order
% (W5-E emergence watch, Phase XXI). Transcribed 2026-11-07 from the dated human
% decisions recorded in docs/sempl_next_steps.md; append new adoptions here.
%
%   adoption(Id, Date, Scope, Kind, origin(Origin), decision(Ref), attempts(N | unknown))
%     Scope   global | domain(D) | domains(Ds)
%     Origin  the method or record that proposed it: epistemic_drive(Probe) for a
%             self-generated probe; otherwise the finding (d1_declarative,
%             s1_live_evidence, s6_evidence, measurement, reviewer)
%     attempts  how many candidate attempts preceded it, when recorded

adoption(a1, '2026-10-11', domains([sales, shuffle_test]), l2_fact_reversal,
         origin(d1_declarative('Phase XIX Finding 9: contradiction between two authored facts')),
         decision('2026-10-11 (2)'), attempts(unknown)).
adoption(a2, '2026-10-11', global, l3_outcome_class(duplicated),
         origin(s1_live_evidence('193 duplicate-like live outcomes; 22 of 24 untypable conditions')),
         decision('2026-10-11 (1)'), attempts(unknown)).
adoption(a3, '2026-10-11', global, repair_graph_custody_edges,
         origin(d1_declarative('Phase XIX Finding 10: residual errors fall on L3 custody rules')),
         decision('2026-10-11 (3), option (a)'), attempts(unknown)).
adoption(a4, '2026-11-06', global, coherence_rule_revision(r2),
         origin(reviewer('S-5: transient failures are remedied by retry')),
         decision('2026-11-06 reviewer'), attempts(unknown)).
adoption(a5, '2026-11-07', global, engine_gate_coverage(authorize),
         origin(measurement('V3: no locked result moved')),
         decision('2026-11-07 adopt V3'), attempts(3)).
adoption(a6, '2026-11-07', global, l3_outcome_classes([unauthorized, late]),
         origin(s6_evidence('57 and 37 unclassified links, both families')),
         decision('2026-11-07 adopt unauthorized and late'), attempts(unknown)).
adoption(a7, '2026-11-07', domain(engine_maintenance), self_model_gate(guardrail_gate_before_commit),
         origin(capstone('Phase XX K1: the commit was gated by the tests'' order, not their result')),
         decision('2026-11-07 reviewer: K1 real; apply'), attempts(unknown)).
adoption(a8, '2026-11-07', global, engine_gate(revision_gate),
         origin(capstone('Phase XX K2: the discovery loop approved its own problem-definition revisions')),
         decision('2026-11-07 reviewer: K2 real; apply'), attempts(unknown)).
adoption(a9, '2026-11-07', global, l3_agent_classes([attempt_controller, revision_gate]),
         origin(capstone('Phase XX K3: the discovery loop actor had no agent class')),
         decision('2026-11-07 reviewer: K3 real; apply'), attempts(unknown)).
