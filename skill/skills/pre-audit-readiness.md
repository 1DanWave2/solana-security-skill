# Pre-Audit Readiness

An external audit is expensive and time-boxed. You get more from it (and pay less) if the program arrives audit-ready: scoped, threat-modeled, free of the obvious bug classes, and covered by tests that already encode the invariants. This file is the workflow that wraps the vulnerability-class files.

## Why pre-audit matters

Auditors charge by time. Time spent re-finding a missing signer check or an unchecked subtraction is time not spent on the deep, protocol-specific logic only they will catch. A pre-audit pass:
- Removes the cheap findings so the audit budget goes to the expensive ones
- Forces the team to write down invariants (most teams have never done this explicitly)
- Surfaces the test gaps that would have let a bug ship

This is the single highest-leverage thing a builder can do before mainnet.

## Step 1: Scope

Write down, before reading code for bugs:
- Which programs and which instructions are in scope (and which are explicitly NOT)
- The exact commit / version under review
- External dependencies (oracles, token programs, other on-chain programs called via CPI)
- The trust boundary: what is assumed trusted (admin keys, off-chain keepers) versus adversarial (all users, all passed accounts)

A finding only means something relative to scope. "The keeper can grief the protocol" is not a finding if the keeper is trusted and that is documented; it IS a finding if the keeper is meant to be permissionless.

## Step 2: Threat model

Enumerate actors and their goals:

| Actor | Capability | Goal |
|-------|------------|------|
| Anonymous user | Submit any tx, pass any account, deploy a program | Steal funds, mint value, break invariants |
| Funded attacker | Move markets, sandwich, flash-fund | Manipulate price, profit from rounding |
| Malicious mint creator | Ship a Token-2022 mint with hooks/fees/permanent delegate | Drain or trap protocol vaults |
| Compromised admin | Hold an admin key | Rug; assess blast radius and timelocks |
| Other on-chain program | Be the target of a CPI, or call into this program | Reenter, escalate privilege |

For each actor ask: what is the worst they can do, and what check stops them? Map each threat to a vulnerability-class file (account-validation, pda-and-cpi, anchor-constraints, arithmetic-and-precision, oracles-and-tokens).

## Step 3: Invariants

State what must ALWAYS be true. These are the things the report and the tests defend. Examples:

- Conservation: total tokens in == total tokens accounted for (no mint from nothing)
- Authority: only the stored authority can perform privileged actions
- Uniqueness: one PDA per (user, market); no collisions
- Solvency: total collateral value >= total debt value at all times
- Monotonicity: a share's price per asset never decreases except by documented fees
- Access: closed/uninitialized accounts cannot be used

Every invariant should map to (a) a check in the code that enforces it and (b) a test that tries to violate it. Missing either is a gap.

## Step 4: Run the vulnerability-class review

Go instruction by instruction. For each, load the relevant file from this skill and answer its checklist:

- account-validation.md: signer, owner, data matching, type confusion, init, duplicates, close, sysvars, rent
- pda-and-cpi.md: canonical bump, seed collisions, PDA sharing, arbitrary CPI, privilege escalation
- anchor-constraints.md: has_one, init_if_needed, close, realloc, constraint correctness, remaining_accounts, UncheckedAccount
- arithmetic-and-precision.md: overflow, division order, rounding direction, scaling, casts
- oracles-and-tokens.md: Pyth/Switchboard staleness and confidence, manipulation, token program assumptions, Token-2022 extensions

## Step 5: Test and invariant gap analysis

For each finding and each invariant, ask: is there a NEGATIVE test that would have caught this? Most suites test the happy path only. The pre-audit deliverable includes the missing tests:

- Negative tests: attacker passes wrong owner, wrong signer, substituted account, duplicate account, non-canonical bump, already-initialized account, closed-then-revived account
- Boundary tests: zero amounts, max amounts, first depositor, dust, rounding edges
- Oracle tests: stale price, wide confidence, manipulated price, missing feed
- Token tests: Token-2022 mint with transfer fee / permanent delegate / hook, frozen account
- Invariant tests / fuzzing: assert each invariant holds after random sequences of instructions

## Step 6: Tooling (current as of mid 2026)

Run these, but treat them as a floor, not a ceiling. They catch known patterns, not novel logic bugs.

| Tool | Purpose | Note |
|------|---------|------|
| `cargo audit` | Known-vulnerable dependencies (RustSec advisory db) | Always run |
| `cargo clippy -W clippy::arithmetic_side_effects -W clippy::unwrap_used -W clippy::expect_used` | Raw arithmetic, panics in production paths | Treat warnings as findings |
| Anchor build + discriminator checks | First line of defense for typed accounts | Built in, not a tool |
| LiteSVM / Mollusk | Fast in-process program tests for negative cases | Current standard test harnesses |
| Trident (Ackee) | Coverage-guided / manually-guided fuzzing of instructions | Most mature Solana fuzzer |
| Crucible (Asymmetric Research) | Invariant fuzzing over LiteSVM | Newer; good for invariant assertions |
| X-Ray (Sec3) | Static analysis for missing checks, overflow, account validation | Open source; integrate in CI |

Static analysis caveat: a clean static run does not mean secure. The hard bugs are protocol-specific logic and rounding, which scanners do not understand. (A maintained canonical Semgrep ruleset for Solana was not verified at time of writing; do not present one as authoritative.)

## Step 7: Readiness verdict

Conclude with a verdict for the report (see report-template.md):

- READY: scope and invariants documented; no open high/critical findings; negative + invariant tests present; tooling clean
- READY WITH CONDITIONS: minor findings open with clear remediation, audit can proceed in parallel
- NOT READY: open high/critical findings, or no invariant/negative tests, or undocumented trust assumptions; fix before paying for an audit

## Readiness checklist

- [ ] Scope, version/commit, and trust boundary written down
- [ ] Threat model: actors, capabilities, goals enumerated
- [ ] Invariants stated, each mapped to a code check and a test
- [ ] Every instruction walked through all five vulnerability-class checklists
- [ ] Negative tests exist for each finding and each access check
- [ ] Boundary and oracle and Token-2022 tests exist
- [ ] Invariant fuzzing or at least invariant assertions in tests
- [ ] `cargo audit` and security clippy lints clean
- [ ] A static analyzer has been run and triaged
- [ ] Readiness verdict assigned
