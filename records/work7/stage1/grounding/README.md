# A4 grounding case — "which decision authorised this payment?"

A worked, public example in schema.org JSON-LD (`invoice_case.jsonld`): a buyer's
controller approves invoice INV-1 (`AuthorizeAction`), and the AP clerk then pays INV-1,
INV-2 and INV-1 again (`PayAction`). INV-2 was never approved; the third payment
duplicates the first. The case is constructed for Work 7;
the entities are fictitious.

**Competency question.** For each payment: which decision authorised it, and who made
that decision? An agent grounded on this vocabulary must answer it to say whether its own
payment was authorised.

**What the vocabulary offers.** `PayAction` (with its superclasses `TradeAction`,
`Action` and `Thing`) has no property whose meaning is "authorised by". The right answer
(`payment1 ← approval1`, `payment2 ← none`, `payment3 ← none`) can only be reached by a join the vocabulary
does not state: "an `AuthorizeAction` on the same object, by another agent, earlier".
That join is a convention of the reader. It breaks when:

- there are two approvals of one invoice;
- an approval is withdrawn;
- an approval covers a different amount;
- the approval is of a payment run rather than of the invoice.

The generic `participant` can name the controller, but it names a party, not the
decision.

`check_grounding.py` makes this mechanical:

- it lists every property available on `PayAction`;
- it shows that none matches the authorisation markers used by the custody audit;
- it answers the competency question by the convention join, and with the extension
  property `ex:authorizedBy` (a stand-in for the cure in Track A Stage 2);
- it validates both versions with schema.org's own published SHACL shapes.
