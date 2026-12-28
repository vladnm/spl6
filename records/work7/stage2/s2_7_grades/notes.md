# S2-7 notes: the hand-over grade hypothesis (2026-11-15)

Generated tables: `results.md`, `matches.tsv`, `handover.tsv`, `labels_author.tsv`,
`labels_llm.tsv`, `route2.tsv`, `seeded.tsv`.

The author labels were frozen by hash, recorded in `FROZEN.md`, before the model labelled the
same list.

## Pre-registered result

| | |
|---|---|
| Verdict, primary reading (author sense check) | **C (rejected)** |
| Verdict, mechanical reading | C |
| Prediction | C if DPV fills sender and recipient but states no *between*: **held** |

- **Vocabulary-level hand-over gap:** PROV-O, P-Plan and ODRL have one. schema.org has only
  class-level recipient gaps, and DPV fills both roles (S2-6), so neither has one.
- **Matches:** 147 terms match a stem, 20 of them labelled yes by the author.
  - PROV-O and P-Plan match no stem at all.
  - ODRL matches `Offer` (a proposed policy) and `deliveryChannel`. Both are labelled no, as
    predicted.
  - DPV matches 10 terms, all labelled no.
- **Second route:** the Python scan, with its own tokeniser, agrees on all 147 matches.
- **Seeded removals:** 20 of 20 behave as required.
- **Sense check:** 132 of 147 labels agree with the pinned model, κ 0.557.

## Sensitivity (not pre-registered; computed after the verdict)

The 15 disagreements:

| Terms | Author | Model |
|---|---|---|
| schema.org's 8 offer terms (`Offer`, `AggregateOffer`, `OfferForLease`, `OfferForPurchase`, `itemOffered`, `offers`, `makesOffer`, `offeredBy`) | yes | no |
| `KeepProduct`, `copyrightHolder`, `ownedFrom` (schema.org held) | no | yes |
| DPV's 3 owned spaces (held) | no | yes |
| DPV `ContractOffered` (between) | no | yes |

- **Under the model's labels the verdict is B (whole scale).**
- The verdict is decided by **one label: `dpv:ContractOffered`**, "status representing
  contract has been offered to a party or to parties for reviewing and signing". With only
  that label changed to yes, the author labels give B as well.
- schema.org's offer terms do not matter here: its delivery terms (`OrderInTransit`,
  `ParcelDelivery`, …) state *between* under both label sets.

## Reading

1. **Robust under every reading** (both label sets, both readings): **the hypothesis as
   worded is rejected.** PROV-O, P-Plan and ODRL lack all three grades, not the middle one.
   Outcome A is excluded.
2. **Also robust:** the vocabularies with a hand-over gap share one class, **no custody scale
   at all**. That is a single, explainable gap class, but not a missing middle grade.
3. **Fragile:** whether every vocabulary *without* the gap states *between*. That decides B
   against C, and it turns on whether a contract offered for signing is an object in the
   *between* grade of custody.
   - The author's rule said no: a status of a contract's lifecycle, not of an object passing
     between parties.
   - The model said yes.

   This is a judgement for the human.
4. **A finding either way:** DPV fills sender and recipient (`hasDataExporter`, and the
   descendants of `hasRecipient`) **while stating no custody state of the data itself**. A
   vocabulary can name both ends of a hand-over without a custody scale. So having the
   hand-over roles and having the grades are separable, which is what outcome C says.
