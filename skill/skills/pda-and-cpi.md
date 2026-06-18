# PDAs and Cross-Program Invocation

PDAs (Program Derived Addresses) are deterministic program-owned accounts. CPIs (Cross-Program Invocations) let one program call another. Both are where privilege escalation and account-substitution bugs concentrate.

## Part A: PDAs

### Canonical bump

`find_program_address(seeds, program_id)` searches bumps from 255 downward and returns the FIRST off-curve result. That highest valid bump is the canonical bump and is deterministic for a given seed set.

`create_program_address(seeds_with_bump, program_id)` does NOT search. It accepts ANY bump you give it. Multiple non-canonical bumps can yield valid, distinct addresses for the same logical seeds.

The attack: if the program derives a PDA with a user-supplied bump via `create_program_address` and does not pin the canonical bump, an attacker supplies a different valid bump, producing a DIFFERENT account for the "same" seeds, bypassing per-user uniqueness or substituting state.

```rust
// WRONG: trusts a user-provided bump, any valid bump passes
let pda = Pubkey::create_program_address(&[b"vault", user.as_ref(), &[bump]], program_id)?;

// RIGHT: derive canonically, or verify against a stored canonical bump
let (expected, canonical_bump) = Pubkey::find_program_address(&[b"vault", user.as_ref()], program_id);
require!(pda == expected, MyError::InvalidPda);
```

Rule: store the canonical bump in the account at init, then on later calls validate with the stored bump.

Anchor:
- `#[account(seeds = [...], bump)]` with no value calls `find_program_address` and enforces the canonical bump. Safe.
- `#[account(seeds = [...], bump = account.bump)]` uses a stored bump. Safe and cheaper IF the stored bump was the canonical one written at init. Verify the stored bump's provenance.
- A user-passed bump argument used in seeds without canonical verification is a finding.

### Seed collisions

If two distinct logical entities can produce the same seed bytes, their PDAs collide and one can overwrite or impersonate the other.

Common cause: concatenating variable-length seeds without a separator. `[user_a, name_b]` and `[user_ab, name]` can produce identical bytes.

```
WRONG seeds: [b"acct", username_bytes, room_bytes]   // "ab"+"c" == "a"+"bc"
RIGHT seeds: [b"acct", &username.len().to_le_bytes(), username, room]
             or use fixed-length seeds (pubkeys, fixed arrays)
```

Check: are all variable-length seed components length-prefixed or fixed-length? Are there two code paths that could derive the same address for different meanings?

### PDA sharing

One PDA used as the authority for multiple unrelated domains (e.g. one signer PDA for every user's vault) lets one user's operation move another user's funds, because the same PDA can sign for all of them.

Check: is the signing PDA scoped to the specific resource (seeds include the user / market / mint), or is it a single global authority that signs for everyone's assets?

## Part B: Cross-Program Invocation (CPI)

### Pin the target program id (arbitrary CPI)

When a program does a CPI, the program being called is just another account in the list. If the program does not verify which program it is calling, an attacker substitutes a malicious program at that slot.

```rust
// WRONG: invoke whatever program was passed in
invoke(&ix, &[from.clone(), to.clone(), token_program.clone()])?;
// attacker passes their own program as `token_program`

// RIGHT: verify the program id first
require!(token_program.key == &spl_token::ID, MyError::InvalidProgram);
```

Anchor mitigates this when you use typed program accounts: `Program<'info, Token>` checks the program id. A raw `AccountInfo` used as a CPI target does not. For Token-2022, the expected id differs (see oracles-and-tokens.md): never hardcode classic `spl_token::ID` if a Token-2022 mint is in scope; use the token program account that matches the mint.

### Do not over-grant signer privileges (CPI privilege escalation)

`invoke_signed` makes a PDA sign for the inner instruction. If the seeds you sign with are broader than the operation needs, or if the inner program is attacker-chosen, you have handed your program's authority to that callee.

Check:
- Are the `invoke_signed` seeds the minimal, correct seeds for THIS resource?
- Is the inner program a trusted, id-pinned program?
- Does any signer privilege or writable account flow into a CPI to an unverified program?

### Account passthrough

When forwarding accounts into a CPI, the inner program inherits the signer/writable flags. Confirm you are not forwarding a signer or a writable account into an untrusted callee that could abuse it.

## PDA and CPI checklist

- [ ] Every PDA derivation uses the canonical bump (`find_program_address` or a verified stored bump), never an unverified user-supplied bump
- [ ] Variable-length seeds are length-prefixed or fixed-length (no collisions)
- [ ] No two code paths can derive the same PDA for different meanings
- [ ] Signing PDAs are scoped per-resource, not a single shared global authority
- [ ] Every CPI target program id is verified (or a typed `Program<'info, T>` is used)
- [ ] Token CPIs use the token program that matches the mint (classic vs Token-2022), not a hardcoded assumption
- [ ] `invoke_signed` seeds are minimal and correct; no over-broad signing
- [ ] No signer/writable account is forwarded into an unverified program
