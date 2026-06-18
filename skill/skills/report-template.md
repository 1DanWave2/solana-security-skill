# Report Template

Output the review as a structured report. Goal: a maintainer can read it top to bottom, understand the risk, and fix each finding without asking follow-up questions. One finding per issue, ordered by severity.

## Severity model

Severity = likelihood times impact. Be honest in both directions: do not inflate to look thorough, do not bury a real critical as "informational".

| Severity | Meaning |
|----------|---------|
| Critical | Direct loss of funds or mint-from-nothing, reachable by an unprivileged attacker, low cost |
| High | Loss of funds or broken core invariant, but requires a condition (specific state, cost, or timing) |
| Medium | Limited loss, griefing, or invariant break with meaningful constraints on exploitability |
| Low | Minor impact, hard to exploit, or requires an unlikely precondition |
| Informational | No direct security impact; code quality, hygiene, defense-in-depth, gas/CU |

If exploitability is uncertain, say so and downgrade to a question for the auditor rather than asserting a critical you cannot prove.

## Report structure

````markdown
# Security Review: <program name>

- Reviewer: <name>
- Date: <date>
- Commit / version: <hash or version>
- Scope: <programs / instructions reviewed>
- Out of scope: <what was excluded and why>
- Methodology: pre-audit lifecycle (scope, threat model, vulnerability-class review, test-gap analysis)

## Summary

<2-4 sentences: what the program does, overall risk posture, count of findings by severity, and the readiness verdict.>

| Severity | Count |
|----------|-------|
| Critical | 0 |
| High | 0 |
| Medium | 0 |
| Low | 0 |
| Informational | 0 |

Readiness verdict: READY / READY WITH CONDITIONS / NOT READY

## Threat model (brief)

<Actors, trust boundary, and the key invariants this review defended.>

## Findings

### [C-01] <Short title>

- Severity: Critical
- Location: <file:line, instruction, account>
- Class: <e.g. missing owner check / arbitrary CPI / rounding>

Description:
<What the code does and why it is wrong. Reference the exact account or computation.>

Impact:
<What an attacker gains and which invariant breaks. Concrete: "an attacker drains the vault by ...".>

Proof of concept (optional, defensive):
<A description of the call sequence that triggers it, or a failing test. Root cause and steps, not a weaponized exploit.>

Recommendation:
<The specific fix: add `has_one = vault`, use `checked_sub`, pin the program id, etc. Show the corrected snippet when short.>

---

### [H-01] <title>
...

### [M-01] <title>
...

### [L-01] <title>
...

### [I-01] <title>
...

## Test and invariant gaps

<List the negative tests, boundary tests, oracle/Token-2022 tests, and invariant/fuzz targets that are missing. Each gap maps to a finding or an invariant.>

## Readiness verdict and next steps

<Verdict with justification. What must be fixed before an external audit, and what can proceed in parallel.>
````

## Writing guidance

- One finding per issue. If the same root cause appears in three instructions, it is one finding with three locations, noted as systemic.
- Location must be precise: file, line, instruction, and the specific account or expression.
- Impact must be concrete and tied to an invariant. "This is insecure" is not a finding. "An attacker passes an unrelated vault because `has_one` is missing, draining user funds" is.
- Recommendation must be actionable: name the constraint, the checked-math call, or the id check, and show the fixed code when it is short.
- Keep prose tight and technical. No filler, no hedging beyond honest uncertainty.
- Mark anything you could not fully verify as a question for the auditor, not a confirmed finding.

## Finding ID scheme

`<severity-letter>-<number>`: C-01, H-01, H-02, M-01, L-01, I-01. Stable IDs make remediation tracking and re-review straightforward.
