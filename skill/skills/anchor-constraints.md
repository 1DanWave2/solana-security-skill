# Anchor Constraints and Footguns

Anchor (1.0.x as of mid 2026) removes much of the manual account validation surface by generating checks from `#[account(...)]` constraints and an 8-byte discriminator. The risk shifts: the bug is no longer a forgotten check, it is a constraint that is missing, wrong, or does not enforce what its name implies. Read what each constraint actually does, not what it sounds like.

## Constraints that ARE security checks

| Constraint | What it actually enforces |
|------------|---------------------------|
| `Signer<'info>` / `signer` | The account signed the transaction |
| `Account<'info, T>` | Owner is this program AND the 8-byte discriminator matches T (type safety) |
| `has_one = field` | `this_account.field == field.key()` (links accounts to trusted state) |
| `seeds = [...], bump` | PDA derivation with canonical bump (calls find_program_address) |
| `seeds = [...], bump = stored` | PDA with a stored bump (verify the stored bump is canonical) |
| `seeds::program = expr` | PDA is derived under a different program id |
| `owner = expr` | `account.owner == expr` (use for accounts owned by other programs) |
| `address = expr` | The account key equals a specific pubkey |
| `constraint = <bool expr>` | Arbitrary custom predicate; the catch-all for invariants Anchor cannot express |
| `token::mint`, `token::authority` | Token account's mint and authority match |
| `token::token_program = expr` | Which token program (classic vs Token-2022) |
| `associated_token::mint/authority` | The account is the canonical ATA |
| `mint::authority`, `mint::decimals` | Mint properties match |

`InterfaceAccount<'info, T>` plus `token_program` is how you support both classic SPL-Token and Token-2022 in one program. Hardcoding `Program<'info, Token>` rejects Token-2022 accounts (may be intended, may be a bug, confirm).

## The footguns

### init_if_needed (reinitialization)

`init_if_needed` requires the `init-if-needed` cargo feature on `anchor-lang`, because it is dangerous. If the account already exists, the instruction body STILL RUNS. If that body sets balances, authorities, or config, an attacker calls the instruction again on an existing account to reset it.

```rust
// Footgun: re-running this resets `amount` to 0 and re-points authority
#[account(init_if_needed, payer = user, space = 8 + 40)]
pub vault: Account<'info, Vault>,
// then in the handler: vault.amount = 0; vault.authority = user.key();
```

Review rule: wherever `init_if_needed` is used, the handler MUST guard against re-running on an already-initialized account. Either branch on a freshly-initialized flag, or prove that re-running is idempotent and harmless. Prefer plain `init` if the account should only ever be created once.

### Missing has_one (account substitution)

A struct that takes `state` and `vault` separately, with no `has_one = vault`, lets an attacker pass a real-but-unrelated vault. The types check out, the owner checks out, but it is not THIS state's vault.

```rust
// WRONG: nothing ties vault to state
pub state: Account<'info, State>,
#[account(mut)]
pub vault: Account<'info, TokenAccount>,

// RIGHT
#[account(has_one = vault)]
pub state: Account<'info, State>,
```

For every account pair that has a logical relationship, confirm a `has_one` (or `constraint`/`seeds`) enforces it.

### Wrong or missing close

`#[account(close = destination)]` is the correct close: it drains lamports, zeros data, and sets `CLOSED_ACCOUNT_DISCRIMINATOR` so the account cannot be revived and reloaded. Manual "close" code in an Anchor handler (just transferring lamports out) is a revival bug. Check: are accounts closed via the `close` constraint, or by hand?

### close without authorization

`close = destination` does not check WHO is allowed to close. Pair it with `has_one = authority` + `Signer` (or a `constraint`) so only the rightful owner can trigger the close and choose the destination.

### realloc footguns

`realloc = space, realloc::payer = payer, realloc::zero = bool` resizes data. If `realloc::zero = false` on a GROW, the new bytes are NOT zeroed and may contain stale data from a previous larger size. Set `realloc::zero = true` when growing into space that must start clean. Confirm rent is handled (Anchor moves the lamport delta to/from the payer).

### Constraint that looks right but is not enforced

`constraint = user.balance > 0` only runs if `user` is a typed account in the struct and the expression is correct. A constraint referencing a field on an `UncheckedAccount`, or a constraint with inverted logic, silently fails to protect. Read each `constraint` expression and confirm it is the predicate you think it is.

### remaining_accounts (unvalidated)

`ctx.remaining_accounts` is a raw `&[AccountInfo]`. Anchor applies ZERO constraints to them. Programs that loop over remaining accounts (multi-account settlement, batch ops) must manually re-apply every check: owner, signer, key, discriminator, duplicates. This is a frequent finding: the typed accounts are airtight, the remaining_accounts loop is wide open.

```rust
for acc in ctx.remaining_accounts {
    require!(acc.owner == &expected_program, MyError::BadOwner); // manual, required
    // ...plus key/type/duplicate checks
}
```

### UncheckedAccount / AccountInfo

Every `UncheckedAccount` and raw `AccountInfo` is a hole Anchor does not fill. Anchor 1.0 requires a `/// CHECK:` doc comment explaining WHY it is safe. Read that comment critically: does the stated reason actually hold? An unjustified `UncheckedAccount` used in a privileged path is a finding.

## Anchor review checklist

- [ ] Every `init_if_needed` handler is safe to re-run, or should be plain `init`
- [ ] Every logically-related account pair is tied with `has_one` / `seeds` / `constraint`
- [ ] Accounts are closed via `close =`, not manual lamport transfer
- [ ] Close paths verify WHO may close (authority + signer)
- [ ] `realloc::zero` is correct for grow operations
- [ ] Every `constraint =` expression actually encodes the intended invariant
- [ ] Every `remaining_accounts` element is manually re-validated (owner, key, type, signer, duplicates)
- [ ] Every `UncheckedAccount` / `AccountInfo` has a `/// CHECK:` whose justification truly holds
- [ ] Token accounts use `InterfaceAccount` + `token_program` if Token-2022 is in scope
- [ ] PDA bumps are canonical (`bump` or a verified stored bump)
