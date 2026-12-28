# LG-3 recorded generator replies

Verbatim, unedited replies from the Anthropic Messages API, model
**`claude-sonnet-5`** (returned model id recorded per call in `manifest.pl`),
captured 2026-10-04 19:22 → 2026-10-05 08:28 (-0700) by `tests/lg3_capture.pl`.
Pre-registration: `docs/sempl_next_steps.md`, Phase IV, "LG-3 claim-spec"
(commits 445c378 and 0e49a8a precede the first call).

- Provider-default sampling (Sonnet 5 rejects `temperature`), no tools, no system
  prompt, one independent call per cell, `max_tokens` 16000. "Seed" = independent
  repeat index. All 207 calls ended `end_turn`.
- Prompt = `live_generator_eval:lg3_prompt/2` (LG-2's `request_prompt/2` + output
  schema + 48-verb SEMPL vocabulary) over the FULL or DEGRADED request.
- Only `text` content blocks are kept, concatenated, written byte-for-byte.
- `va/<subject>_<full|degraded>_<seed>.txt` — V-a′: moon, earth, comet, tide,
  eclipse, pendulum × 2 arms × seeds 0–9 (120 calls).
- `vb/<case>_full_<seed>.txt` — V-b: the 29 held-out dropout cases in
  `src/heldout_dropout.pl` × seeds 0–2 (87 calls).
- Usage: 211,297 input + 126,706 output tokens (≈ $1.69 at $2 / $10 per MTok).
- The API key was read from the environment at call time and is not recorded
  anywhere in this directory.
