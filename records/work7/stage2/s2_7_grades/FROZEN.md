# S2-7: author labels frozen before the model labels

- **Frozen:** 2026-11-15T22:50:59Z, before `s2_7_grades.pl llm` was run.
- **`labels_author.tsv`:** sha256 `d63e44aa9be8a4b09bd510d5b5fe56b833bbef62118f3bb14f2b4fbc63ffa02d`.
  147 labels, 20 of them yes.
- **`matches.tsv`:** sha256 `036c9d1f6e677f02e6c2d3f52f2e8155d7c6201e6f3bc16ff9f2838a01b9d757`.

## The rule

A term is labelled yes when an instance or value of it asserts that a particular object is in
that custody grade relative to a party:

- **held:** a party holds or owns it;
- **between:** it is offered to a party, or on its way to one (in transit, being shipped or
  delivered);
- **released:** a party gave it up or returned it.

Policies, prices, times, methods, labels, counts, and statuses of things that are not objects
passing between parties are labelled no. Examples:
- reservations and incentives "on hold" or "pending";
- contract or legal-basis statuses;
- music releases;
- owned spaces.

## Yes labels

- **schema.org, held:** `OwnershipInfo`, `owner`, `owns`, `holdingArchive`.
- **schema.org, between:**
  - offers: `Offer`, `AggregateOffer`, `OfferForLease`, `OfferForPurchase`, `itemOffered`,
    `offers`, `makesOffer`, `offeredBy`;
  - deliveries: `DeliveryEvent`, `ParcelDelivery`, `OrderInTransit`, `deliveryStatus`,
    `itemShipped`, `orderDelivery`.
- **schema.org, released:** `ReturnAction`, `OrderReturned`.

Every other match is labelled no, including:
- ODRL `Offer` (a proposed policy) and `deliveryChannel`;
- DPV `ContractOffered`, `OfferContract`, the `*Pending` statuses, `DeliveryOfGoods` (a
  purpose) and the owned spaces.

The commit was not made at freeze time, because no commit had been requested. The hash above
is the freeze record.
