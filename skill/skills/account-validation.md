# Account Validation (Sealevel Attack Classes)

The Solana runtime hands your program a list of accounts. It does NOT verify that they are the accounts you expected. It does not check ownership relationships, types, or signing intent beyond marking which accounts are signers and which are writable. Every other relationship is the program's job. Most real Solana exploits live here.

Review each instruction against every check below. For native Rust, all of these are manual. For Anchor, many map to constraints (see anchor-constraints.md), but verify the constraint is actually present.

## 1. Signer checks (signer authorization)

The account that authorizes a state change must have signed the transaction.

```rust
// WRONG: any account can be passed as "authority", nothing proves consent
let authority = next_account_info(iter)?;
state.owner = authority.key; // attacker passes victim's pubkey, no signature

// RIGHT: require the signature
if !authority.is_signer {
    return Err(ProgramError::MissingRequiredSignature);
}
```

Ask: for every privileged action (withdraw, set admin, close, mint), is `is_signer` checked on the right account? Anchor: `Signer<'info>` or `#[account(signer)]`. A common bug is checking that SOME account signed, not that the AUTHORITY signed.

## 2. Owner checks

An account you read or trust must be owned by the program that is supposed to own it. A data account you deserialize must be owned by YOUR program. A token account must be owned by the SPL token program.

```rust
// WRONG: deserialize without checking owner, attacker passes a fake account
//        owned by their own program with attacker-chosen bytes
let config = Config::try_from_slice(&account.data.borrow())?;

// RIGHT
if account.owner != program_id {
    return Err(ProgramError::IllegalOwner);
}
```

This was the Cashio root cause (March 2022, ~$52M): a fabricated account was accepted with no chain-of-trust validation up the account tree, enabling an infinite mint. Anchor's `Account<'info, T>` checks the owner for you; a raw `AccountInfo` or `UncheckedAccount` does not.

## 3. Account data matching (key / relationship checks)

Owning the right type is not enough. The account must be the SPECIFIC account this instruction expects.

```rust
// WRONG: vault is owned by token program and is a token account, but is it
//        THIS user's vault, or an attacker's token account?
// RIGHT: tie it to state you already trust
if vault.key != &state.vault {
    return Err(ProgramError::InvalidArgument);
}
```

Anchor: `has_one = vault` enforces `state.vault == vault.key()`. Without an explicit link, an attacker substitutes a look-alike account (Crema Finance, July 2022: a fake unvalidated tick account manipulated fee math).

## 4. Type confusion (type cosplay)

Two account types with the same byte layout can be deserialized as each other unless a discriminator distinguishes them.

```rust
// WRONG: User and Admin structs have the same size; bytes of one deserialize
//        cleanly as the other. Attacker passes a User where Admin is expected.
```

Defense: a unique discriminator (type tag) as the first bytes of every account, checked on load. Anchor adds an 8-byte discriminator automatically and checks it. Native programs must add and check their own tag. Confirm: does every account type carry and verify a discriminator?

## 5. Initialization and reinitialization

An init path that can run twice lets an attacker reset state.

- Check init sets a flag / discriminator and refuses to run if already set.
- Native: reject if the account is already initialized (`is_initialized`).
- Anchor `init` rejects an already-initialized account. Anchor `init_if_needed` does NOT (see anchor-constraints.md) and is the classic reinitialization footgun.

## 6. Duplicate mutable accounts

If the same instruction takes two accounts of the same kind (e.g. `from` and `to`) and the caller passes the SAME account for both, the program may double-count or zero-out balances.

```rust
// Defense: reject when keys collide
if from.key == to.key {
    return Err(ProgramError::InvalidArgument);
}
```

Anchor 1.0 disallows duplicate mutable accounts by default for serializing account types and requires an explicit `dup` constraint when intentional. On older Anchor or native, check manually.

## 7. Closing accounts (revival / reinitialization)

A naively closed account can be revived in the same transaction by re-funding it before the runtime garbage-collects it, restoring its old data.

Secure native close requires all three steps:
1. Zero the account data.
2. Send all lamports to the destination.
3. Reassign the account owner to the System Program.

Zeroing data alone is not enough; if the account stays owned by your program and gets re-funded, the old (zeroed, but reloadable) account persists. The hardened pattern also writes a CLOSED sentinel discriminator and rejects it on future loads. Anchor `#[account(close = dest)]` does all of this and sets `CLOSED_ACCOUNT_DISCRIMINATOR`. See pda-and-cpi.md and anchor-constraints.md.

## 8. Sysvar and account-address checks

Programs that read sysvars (Clock, Rent, Instructions, SlotHashes) by passing them as accounts must verify the account is the real sysvar, not an attacker-supplied spoof.

```rust
// RIGHT: check the address, or better, read via the syscall
if clock_account.key != &solana_program::sysvar::clock::id() {
    return Err(ProgramError::InvalidArgument);
}
// Best: let clock = Clock::get()?;  // syscall, cannot be spoofed
```

Prefer `Clock::get()` / `Rent::get()` syscalls over passing sysvars as accounts. If instruction introspection (Instructions sysvar) is used for security decisions, verify the sysvar address.

## 9. Rent exemption

Accounts that persist must be rent-exempt, or they can be reaped. On init, verify the account meets `Rent::minimum_balance(data_len)`. Anchor `init` handles this; native code must check.

## The Sealevel attack checklist (run per instruction)

For each instruction, confirm:

- [ ] Every authority account is checked with `is_signer`
- [ ] Every deserialized data account has its owner checked
- [ ] Every account is tied to trusted state (has_one / explicit key check), not just typed
- [ ] Every account type carries and verifies a discriminator (no type cosplay)
- [ ] Init cannot run twice; reinitialization is rejected
- [ ] Same-key duplicates of mutable accounts are rejected or handled
- [ ] Close path zeros data, drains lamports, reassigns owner, and blocks revival
- [ ] Sysvars are read via syscall or address-checked
- [ ] Persistent accounts are rent-exempt

Reference categories (coral-xyz/sealevel-attacks): signer-authorization, account-data-matching, owner-checks, type-cosplay, initialization, arbitrary-cpi, duplicate-mutable-accounts, bump-seed-canonicalization, pda-sharing, closing-accounts, sysvar-address-checking. Arbitrary CPI, bump canonicalization, and PDA sharing are covered in pda-and-cpi.md.
