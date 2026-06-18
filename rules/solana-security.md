---
globs:
  - "**/*.rs"
exclude:
  - "**/target/**"
---

# Solana Security Rules

These rules apply to Solana program Rust code (Anchor and native). They encode the non-negotiable checks from the solana-security skill. When writing or reviewing program code, enforce them.

## Account validation

- Every authority account in a privileged path must be checked with `is_signer` (or be a `Signer` / `signer` in Anchor).
- Every deserialized data account must have its owner verified (Anchor `Account<T>` does this; raw `AccountInfo` / `UncheckedAccount` does not).
- Tie related accounts together: use `has_one`, `seeds`, or an explicit key check. Correct type and owner is not enough; it must be THIS account.
- Every account type carries and verifies a discriminator (no type cosplay). Anchor adds one automatically.
- Init paths must reject already-initialized accounts. `init_if_needed` handlers must be safe to re-run or use plain `init`.
- Reject same-key duplicates of mutable accounts unless explicitly intended.
- Close accounts via Anchor `close =` (or the full native three-step: zero data, drain lamports, reassign owner) to prevent revival.
- Read sysvars via syscall (`Clock::get()`, `Rent::get()`) rather than passing them as accounts.

## PDAs and CPI

- Derive PDAs with the canonical bump (`find_program_address` or a verified stored bump). Never trust an unverified user-supplied bump.
- Length-prefix or fix the length of variable seeds to prevent collisions.
- Scope signing PDAs per resource; avoid one shared global signing authority.
- Verify every CPI target program id (or use a typed `Program<T>` / `InterfaceAccount`). Do not invoke an attacker-passed program.
- Keep `invoke_signed` seeds minimal; do not forward signer/writable accounts into untrusted programs.

## Arithmetic

- NEVER use raw `+ - * /` on balances, amounts, or supply. Use `checked_*` (or `saturating_*` where correct).
- Set `overflow-checks = true` in the release profile as defense in depth.
- Multiply before divide, widening to `u128` to prevent product overflow.
- State and enforce the rounding direction; round in the protocol's favor for protocol-owned quantities.
- Replace narrowing or sign-crossing `as` casts with checked conversions.

## Oracles and tokens

- Pyth: enforce staleness with `get_price_no_older_than`, bound the confidence interval, scale by `expo`, verify the feed. Never `get_price_unchecked`.
- Switchboard on-demand: enforce `max_stale_slots` and `min_samples`, verify the feed.
- Use manipulation-resistant pricing for value at stake; do not let one-block price moves enable an exploit.
- Do not hardcode the classic SPL-Token program when a Token-2022 mint is possible; route to the token program that owns the mint (`InterfaceAccount` + `token_program`).
- Handle Token-2022 extensions: read the actual received amount under Transfer Fee, detect and handle Permanent Delegate and Transfer Hook mints, handle frozen / non-transferable accounts.

## Production hygiene

- No `unwrap()` / `expect()` / `panic!` in instruction handlers; return a program error.
- Run `cargo audit` and security clippy lints; treat warnings as findings.
- Every `UncheckedAccount` / `AccountInfo` needs a `/// CHECK:` whose justification actually holds.
