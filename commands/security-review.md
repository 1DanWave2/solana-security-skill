---
description: "Run the full pre-audit security review lifecycle on a Solana program and produce a findings report"
---

You are running a pre-audit security review of a Solana program (Anchor or native Rust). This is defensive: root cause and remediation, never weaponized exploits. Take your time and be precise.

## Related Skills

- [SKILL.md](../skill/SKILL.md) - Skill entry point and routing
- [pre-audit-readiness.md](../skill/skills/pre-audit-readiness.md) - Lifecycle, scope, threat model, test gaps
- [account-validation.md](../skill/skills/account-validation.md)
- [pda-and-cpi.md](../skill/skills/pda-and-cpi.md)
- [anchor-constraints.md](../skill/skills/anchor-constraints.md)
- [arithmetic-and-precision.md](../skill/skills/arithmetic-and-precision.md)
- [oracles-and-tokens.md](../skill/skills/oracles-and-tokens.md)
- [report-template.md](../skill/skills/report-template.md)

## Procedure

1. Scope and threat model. Establish in-scope programs/instructions, the commit/version, the trust boundary, the actors, and the invariants. Do not hunt bugs until this is written. Use /threat-model if no model exists.

2. Classify the program: Anchor (Anchor.toml, #[program]), native Rust (entrypoint!), or Pinocchio. Pick the lens.

3. Automated floor (run if a toolchain is present):

```bash
cargo audit
cargo clippy --all-targets -- \
  -W clippy::arithmetic_side_effects \
  -W clippy::unwrap_used \
  -W clippy::expect_used \
  -W clippy::panic
# Anchor.toml present:  anchor build && anchor test
# native:               cargo build-sbf && cargo test
```

Treat warnings as findings to triage, not noise.

4. Walk every instruction against the five vulnerability-class checklists, loading each skill file only when relevant:
   - account-validation: signer, owner, data matching, type confusion, init/reinit, duplicates, close, sysvars, rent
   - pda-and-cpi: canonical bump, seed collisions, PDA sharing, arbitrary CPI, privilege escalation
   - anchor-constraints: has_one, init_if_needed, close, realloc, constraint correctness, remaining_accounts, UncheckedAccount
   - arithmetic-and-precision: overflow, division order, rounding direction, scaling, casts
   - oracles-and-tokens: Pyth/Switchboard staleness and confidence, manipulation, token program assumption, Token-2022 extensions

5. Test and invariant gap analysis: for each finding and each invariant, name the missing negative/boundary/oracle/Token-2022 test and the fuzz target.

6. Write the report using report-template.md: summary with severity counts, threat model, findings (each with severity, location, class, description, impact, recommendation), test gaps, and a readiness verdict (READY / READY WITH CONDITIONS / NOT READY).

## Rules

- Assume every passed account is attacker-controlled until a check proves otherwise.
- Confirm before claiming; mark unproven paths as questions for the auditor, not confirmed criticals.
- Do not inflate severity, do not bury a real critical.
- State version assumptions; this is a pre-audit pass, not a replacement for a professional audit.
