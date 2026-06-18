---
description: "Build the scope, threat model, and invariants for a Solana program before reviewing it"
---

You are building the scope and threat model for a Solana program. This comes BEFORE bug hunting: a finding only means something relative to a documented trust boundary and invariant.

## Related Skills

- [pre-audit-readiness.md](../skill/skills/pre-audit-readiness.md) - Full scope/threat-model/invariant guidance
- [SKILL.md](../skill/SKILL.md) - Skill entry point

## Procedure

1. Scope. Write down:
   - In-scope programs and instructions (and what is explicitly out of scope)
   - The exact commit / version
   - External dependencies (oracles, token programs, CPI targets)
   - The trust boundary: what is trusted (admin keys, keepers) versus adversarial (all users, all passed accounts)

2. Actors. Enumerate and give each a capability and a goal:
   - Anonymous user (submit any tx, pass any account, deploy a program)
   - Funded attacker (move markets, flash-fund, sandwich)
   - Malicious mint creator (Token-2022 hooks / fees / permanent delegate)
   - Compromised admin (blast radius, timelocks)
   - Other on-chain program (CPI target or caller)

3. Invariants. State what must ALWAYS hold (conservation of funds, single authority, PDA uniqueness, solvency, monotonic share price, no use of closed accounts). Map each invariant to (a) the code check that enforces it and (b) the test that tries to violate it.

4. Output a short threat-model document: scope, trust boundary, actor table, invariant list with code/test mapping, and the list of vulnerability classes most relevant to this program (to focus the /security-review).

## Rules

- Do not start finding bugs in this command; produce the model the review will use.
- Be explicit about what is assumed trusted. An undocumented trust assumption is itself a finding.
