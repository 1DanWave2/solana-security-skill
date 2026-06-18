---
name: solana-security
description: "Pre-audit security review for Solana programs (Anchor and native Rust). Takes a program through a structured security lifecycle: scope and threat model, vulnerability-class review (signer/owner/account validation, PDA and CPI, Anchor constraints, arithmetic and precision, oracles and tokens), test and invariant gap analysis, and a structured findings report. Use before paying for an external audit or before mainnet deploy. Defensive and educational. For building programs (not reviewing them), delegate to the core solana-dev skill."
user-invocable: true
---

# Solana Program Security Skill

> Pre-audit readiness and security review for Solana programs. Defensive, educational, MIT.
> For program authoring (writing new Anchor/Pinocchio code), use the core [solana-dev skill](https://github.com/solana-foundation/solana-dev-skill). This skill reviews and hardens.

## What This Skill Is For

Use this skill when the user asks to:

- Review a Solana program (Anchor or native Rust) for security bugs before an audit
- Find missing signer / owner / account validation (Sealevel attack classes)
- Check PDA bump canonicalization, seed collisions, and CPI program-id checks
- Audit Anchor `#[account(...)]` constraints, `has_one`, `close`, `init_if_needed`
- Review arithmetic for overflow, underflow, precision, and rounding bugs
- Review oracle usage (Pyth pull, Switchboard on-demand) for staleness and confidence
- Review SPL Token / Token-2022 (token extensions) assumptions
- Assess pre-audit readiness: scope, threat model, checklist, test/invariant gaps
- Produce a structured findings report with severity and remediation

If the user wants to WRITE a new program, point them to the core solana-dev skill. This skill is the reviewer, not the author.

## What This Skill Is NOT

- Not a substitute for a professional audit. It is a pre-audit hardening pass that catches the common, recurring bug classes so a paid audit goes deeper and cheaper.
- Not an exploit-writing tool. Findings describe root cause and remediation, not weaponized exploits.
- Not a guarantee. "No findings" means "no findings in scope by this checklist", not "safe".

## Operating Procedure

Run the review as a lifecycle. Do not jump straight to grep-ing for bugs.

### Step 1: Scope and Threat Model (always first)

Load [pre-audit-readiness.md](skills/pre-audit-readiness.md). Establish:
- What is in scope (which programs, which instructions, which version/commit)
- Who the actors are (admin, user, attacker with funds, attacker with a fake program)
- What the invariants are (what must always be true: conservation of funds, single mint authority, etc.)
- What is out of scope (frontend, off-chain keeper, RPC trust)

Do not start finding bugs until scope and invariants are written down. A finding only matters relative to an invariant it breaks.

### Step 2: Classify the Program

| Program type | Detect by | Primary lens |
|--------------|-----------|--------------|
| Anchor | `Anchor.toml`, `#[program]`, `#[derive(Accounts)]` | [anchor-constraints.md](skills/anchor-constraints.md) |
| Native Rust | `entrypoint!`, manual `process_instruction` | [account-validation.md](skills/account-validation.md) |
| Pinocchio | `pinocchio` dep, no-std style | [account-validation.md](skills/account-validation.md) (manual checks apply) |

Anchor automates many checks but has its own footguns (`init_if_needed`, missing `has_one`, wrong `close`). Native programs must do every check by hand, so the surface is larger.

### Step 3: Walk the Vulnerability Classes (load files only as needed)

Go instruction by instruction. For each instruction, ask the questions in each file. Load a file only when that class is relevant to the code in front of you (progressive disclosure, keep context small).

| Class | File | Core question |
|-------|------|---------------|
| Account validation | [account-validation.md](skills/account-validation.md) | Is every account checked for signer, owner, type, and key before use? |
| PDA and CPI | [pda-and-cpi.md](skills/pda-and-cpi.md) | Are bumps canonical, seeds collision-free, and CPI targets pinned to a known program id? |
| Anchor constraints | [anchor-constraints.md](skills/anchor-constraints.md) | Do the `#[account(...)]` constraints actually enforce the invariants, or just look like they do? |
| Arithmetic and precision | [arithmetic-and-precision.md](skills/arithmetic-and-precision.md) | Can any math overflow, underflow, truncate, or round in the protocol's favor against the user (or vice versa)? |
| Oracles and tokens | [oracles-and-tokens.md](skills/oracles-and-tokens.md) | Is price data fresh and confidence-bounded? Does the program assume classic SPL-Token when a Token-2022 mint is possible? |

### Step 4: Test and Invariant Gap Analysis

Back in [pre-audit-readiness.md](skills/pre-audit-readiness.md): for each finding and each invariant, ask "is there a test that would have caught this?" List the missing negative tests (attacker calls), fuzz targets, and invariant checks. A pre-audit pass that leaves the test suite unchanged did half the job.

### Step 5: Write the Report

Load [report-template.md](skills/report-template.md). Produce a structured report: summary, scope, methodology, findings (each with severity, location, description, impact, recommendation), and a readiness verdict. Severity uses likelihood times impact. Do not inflate severity to look thorough, and do not bury a critical under "informational".

## Review Mindset (read this once)

- Assume every account is attacker-controlled until a check proves otherwise. On Solana the runtime does not validate account relationships for you; the program must.
- The most common Solana bug is not exotic math. It is a missing check: a missing signer, a missing owner, an account that is the wrong type but deserializes anyway (type confusion / type cosplay).
- "It works in tests" means the happy path works. Security is the unhappy path: what does a malicious caller pass?
- Anchor removes many footguns but adds a few. Never assume a constraint does what its name suggests; read what it actually enforces.
- Confirm before claiming. If you are not sure a path is exploitable, mark it as a question for the auditor, not a confirmed critical. Accuracy over volume.

## Progressive Disclosure (Read When Needed)

| File | When to load |
|------|--------------|
| [account-validation.md](skills/account-validation.md) | Reviewing signer/owner/account checks, type confusion, reinitialization, native programs |
| [pda-and-cpi.md](skills/pda-and-cpi.md) | PDAs, bump seeds, seed collisions, cross-program invocation, privilege escalation |
| [anchor-constraints.md](skills/anchor-constraints.md) | Anchor programs, `#[account(...)]`, `has_one`, `close`, `init_if_needed`, `remaining_accounts` |
| [arithmetic-and-precision.md](skills/arithmetic-and-precision.md) | Math, fees, share/LP accounting, rounding, overflow/underflow |
| [oracles-and-tokens.md](skills/oracles-and-tokens.md) | Pyth, Switchboard, price manipulation, SPL-Token, Token-2022 extensions |
| [pre-audit-readiness.md](skills/pre-audit-readiness.md) | Scope, threat model, full checklist, test/invariant gaps, tooling |
| [report-template.md](skills/report-template.md) | Writing up findings, severity, the final report |

## Commands

| Command | Description |
|---------|-------------|
| /security-review | Run the full pre-audit lifecycle on a program and produce a report |
| /threat-model | Build a scope and threat model for a program before reviewing |

## Agents

| Agent | Purpose |
|-------|---------|
| **solana-security-reviewer** | Drives the full review, finds and writes up vulnerabilities |
| **invariant-engineer** | Designs invariants, negative tests, and fuzz targets to close test gaps |

## Author

Built by DanWave, independent security researcher. github.com/1DanWave2. MIT licensed.
Accurate to the Solana stack as of mid 2026 (Anchor 1.0.x, Pyth pull oracle, Switchboard on-demand, Token-2022). Verify version-specific details against current docs.
