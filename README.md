# Solana Security Skill for Claude Code

A Claude Code skill that turns a coding agent into a Solana program security reviewer. It takes an Anchor or native Rust program through a pre-audit hardening lifecycle (scope, threat model, vulnerability-class review, test-gap analysis, structured findings report) and catches the common, recurring bug classes before you pay for an external audit or ship to mainnet. Defensive and educational, MIT licensed.

> Companion to the [solana-ai-kit](https://github.com/solanabr/solana-ai-kit). For WRITING programs, use the core [solana-dev skill](https://github.com/solana-foundation/solana-dev-skill); this skill REVIEWS and hardens them.

## The Problem It Solves

Solana program security is a top builder pain. The runtime validates almost no account relationships for you, so the most common exploits are missing checks (signer, owner, type confusion), not exotic math. Audits are expensive and time-boxed, and a lot of audit budget gets burned re-finding cheap bugs. This skill does the pre-audit pass: it removes the recurring bug classes, forces the team to write down invariants, and surfaces the missing negative tests, so a paid audit goes deeper and cheaper.

```
+-----------------------------------------------------------------+
|                  solana-security-skill                          |
|                                                                 |
|  SKILL.md  (short, routes to focused files, loads on demand)    |
|     |                                                           |
|     +-- account-validation.md   signer/owner/type/close/reinit  |
|     +-- pda-and-cpi.md          canonical bump, seeds, CPI      |
|     +-- anchor-constraints.md   has_one, init_if_needed, close  |
|     +-- arithmetic-and-precision.md  overflow, rounding, casts  |
|     +-- oracles-and-tokens.md   Pyth, Switchboard, Token-2022   |
|     +-- pre-audit-readiness.md  scope, threat model, test gaps  |
|     +-- report-template.md      severity + findings report      |
|                                                                 |
|  agents/   solana-security-reviewer, invariant-engineer         |
|  commands/ /security-review, /threat-model                      |
|  rules/    solana-security.md (enforced Rust rules)             |
+-----------------------------------------------------------------+
```

## What's Included

### Skill files (progressive disclosure, loaded only when relevant)

| File | Covers |
|------|--------|
| [SKILL.md](skill/SKILL.md) | Entry point. Short router: lifecycle, classification, task routing |
| [account-validation.md](skill/skills/account-validation.md) | Sealevel classes: signer, owner, account matching, type confusion, init/reinit, duplicates, secure close, sysvar spoofing, rent |
| [pda-and-cpi.md](skill/skills/pda-and-cpi.md) | Canonical bump, seed collisions, PDA sharing, arbitrary CPI, CPI privilege escalation |
| [anchor-constraints.md](skill/skills/anchor-constraints.md) | has_one, init_if_needed footgun, close, realloc, constraint correctness, remaining_accounts, UncheckedAccount |
| [arithmetic-and-precision.md](skill/skills/arithmetic-and-precision.md) | Overflow/underflow, division order, rounding direction, scaling, narrowing casts |
| [oracles-and-tokens.md](skill/skills/oracles-and-tokens.md) | Pyth pull oracle, Switchboard on-demand, manipulation, SPL-Token, Token-2022 extensions |
| [pre-audit-readiness.md](skill/skills/pre-audit-readiness.md) | Scope, threat model, invariants, test-gap analysis, tooling, readiness verdict |
| [report-template.md](skill/skills/report-template.md) | Severity model and the structured findings report |

### Agents

| Agent | Model | Purpose |
|-------|-------|---------|
| **solana-security-reviewer** | opus | Drives the full review and writes up findings |
| **invariant-engineer** | sonnet | Designs invariants, negative tests, fuzz targets to close test gaps |

### Commands

| Command | Purpose |
|---------|---------|
| **/security-review** | Run the full pre-audit lifecycle and produce a report |
| **/threat-model** | Build scope, actors, and invariants before reviewing |

### Rules

| Rule | Purpose |
|------|---------|
| **solana-security.md** | Non-negotiable Rust checks (`**/*.rs`), enforced when writing or reviewing program code |

## Vulnerability Coverage

Mapped to the canonical Sealevel attack classes plus the modern Solana surface:

- Missing signer / owner checks, account data matching, type confusion (type cosplay)
- Initialization / reinitialization, secure account closing and revival
- Duplicate mutable accounts, sysvar spoofing, rent exemption
- PDA canonical bump, seed collisions, PDA sharing
- Arbitrary CPI / missing program-id checks, CPI privilege escalation
- Arithmetic overflow/underflow, division order, rounding, precision, narrowing casts
- Anchor constraint misuse: has_one, init_if_needed, close, realloc, remaining_accounts, UncheckedAccount
- Oracle staleness and confidence (Pyth pull, Switchboard on-demand) and price manipulation
- SPL-Token and Token-2022 extensions (transfer fee, transfer hook, permanent delegate, frozen, mint authorities)

## Installation

```bash
git clone https://github.com/1DanWave2/solana-security-skill
cd solana-security-skill
./install.sh                 # personal: ~/.claude  (default, prompts)
./install.sh --project       # project: ./.claude
./install.sh --personal -y   # non-interactive
```

The installer copies the skill to `<base>/skills/solana-security/` and the agents, commands, rules, and CLAUDE.md into the same `.claude` base. An existing CLAUDE.md is backed up.

### Use with solana-ai-kit

This skill is built to plug into the [solana-ai-kit](https://github.com/solanabr/solana-ai-kit) as a security addon. Install it alongside the kit (personal or project `.claude/skills/`), or add it as a git submodule in a kit fork. It complements the kit's `/audit-solana` command with a full, file-routed review lifecycle and a findings-report template.

## Usage Examples

```
"Run a pre-audit security review on this Anchor lending program"
"Build a threat model for my Solana AMM before I review it"
"Check every instruction for missing signer and owner checks"
"Does this program handle Token-2022 transfer-fee and permanent-delegate mints?"
"Find rounding bugs in the share/asset conversion"
"What negative tests am I missing for the close instruction?"
```

## Default Stack Assumptions (mid 2026)

| Area | Assumption |
|------|------------|
| Framework | Anchor 1.0.x (init_if_needed footgun; duplicate mutable accounts disallowed by default) |
| Oracle (Pyth) | Pull oracle via `pyth-solana-receiver-sdk` (push oracle decommissioned) |
| Oracle (Switchboard) | On-demand, slot-based staleness |
| Tokens | SPL-Token and Token-2022 extensions; never assume the token program |
| Testing | LiteSVM, Mollusk, Trident, Crucible; cargo audit; X-Ray (Sec3) |

Re-verify version-specific details against current docs.

## Scope and Limits

This is a pre-audit hardening pass, not a substitute for a professional audit. "No findings" means "no findings in scope by this checklist", not "safe". It is defensive: findings describe root cause and remediation, not weaponized exploits. The reviewer is instructed to confirm before claiming a critical and to flag uncertain paths as questions for the auditor.

## Repository Structure

```
solana-security-skill/
|-- CLAUDE.md                       # Reviewer configuration
|-- README.md                       # This file
|-- LICENSE                         # MIT
|-- install.sh                      # Installer (personal/project/custom)
|
|-- skill/
|   |-- SKILL.md                    # Entry point / router
|   +-- skills/
|       |-- account-validation.md
|       |-- pda-and-cpi.md
|       |-- anchor-constraints.md
|       |-- arithmetic-and-precision.md
|       |-- oracles-and-tokens.md
|       |-- pre-audit-readiness.md
|       +-- report-template.md
|
|-- agents/
|   |-- solana-security-reviewer.md
|   +-- invariant-engineer.md
|
|-- commands/
|   |-- security-review.md
|   +-- threat-model.md
|
+-- rules/
    +-- solana-security.md
```

## License

MIT License - see [LICENSE](LICENSE).

Built by DanWave, independent security researcher. [github.com/1DanWave2](https://github.com/1DanWave2).
