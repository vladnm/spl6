# External vocabularies

The first three are the published vocabularies audited in Paper 5, §4.5; the last three
were added for Work 7 (2026-11-11). All are included unchanged, so the audit runs offline and its results are locked against these exact files.

| File | Vocabulary | Source | Version | Downloaded | sha256 | Licence |
| --- | --- | --- | --- | --- | --- | --- |
| `schemaorg/schemaorg-current-https.ttl` | schema.org | https://schema.org/version/latest/schemaorg-current-https.ttl | "current" release at the download date | 2026-11-07 | `7f15ca89398c4f235f478a4b3b8d1f975d63c5a860b77c8a8fce01f791b7ae2f` | CC BY-SA 3.0 (schema.org) |
| `prov-o/prov-o.ttl` | W3C PROV-O | https://www.w3.org/ns/prov-o | W3C Recommendation 2013-04-30 | 2026-11-07 | `7d203989f67b38bca572253942acc5a1bf24ce3ccfece16f072dcb4be2b79a96` | W3C Software and Document License |
| `w3c-org/org.ttl` | W3C Organization Ontology | https://www.w3.org/ns/org | 0.8 | 2026-11-07 | `3e01f89a17475a88f8b1606ca0fae04800d34dbbf93adc6db12dc30929848729` | ODC PDDL 1.0 (declared in the file) |
| `odrl/ODRL22.ttl` | W3C ODRL Information Model (vocabulary) | https://www.w3.org/ns/odrl/2/ODRL22.ttl | 2.2 | 2026-11-11 | `7895765e80d86d1d0349d945a28b8a2479f03169572345080a5b3e561ef31457` | W3C (dct:license in the file: W3C IPR notice) |
| `p-plan/p-plan.owl` | P-Plan (plans of scientific processes) | http://purl.org/net/p-plan# (RDF/XML by content negotiation) | 1.3 (modified 2014-03-12) | 2026-11-11 | `b426b2b8471f41a337256d3248fc0f595be8bc83e3969ac27c1dc51f689c5b32` | CC BY 4.0 (declared in the file) |
| `dpv/dpv-owl.ttl` | W3C DPVCG Data Privacy Vocabulary, OWL serialisation | https://w3id.org/dpv/owl | 2.3 | 2026-11-11 | `af2aa4776ac7afe4c6c66b310fe4b7cbb4ef12bddfc2092cf30c9ebf524112a5` | W3C Software and Document License (2023), per the w3c/dpv repository's LICENSE.md, checked 2026-11-16: copying and redistribution permitted for any purpose, with the licence notice and existing notices kept, and modifications marked as derived. Not declared inside the file itself. |
| `schemaorg/schemaorg-shapes.shacl` | schema.org's published SHACL shapes (Work 7 A3 baseline) | https://schema.org/version/latest/schemaorg-shapes.shacl | "latest" at the download date | 2026-11-11 | `f28fded108fc8f4bbb7a9112d927ffb3bccf0bb1b89848f9207dc59af83a9748` | CC BY-SA 3.0 (schema.org) |

To verify the files: `shasum -a 256 data/external/*/*.ttl data/external/*/*.owl data/external/*/*.shacl`.
