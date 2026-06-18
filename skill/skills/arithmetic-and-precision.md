# Arithmetic and Precision

Financial logic on Solana runs in fixed-width integers. There are no floats in trustable on-chain math. Bugs here drain protocols quietly: a rounding direction that always favors the caller, an overflow that wraps a balance to a huge number, a fee that truncates to zero.

## Overflow and underflow

In release builds (which is what ships) Rust integer overflow WRAPS by default unless you opt into checks. A subtraction that underflows wraps a `u64` to near `u64::MAX`.

```rust
// WRONG: silent wrap in release
let remaining = balance - amount;        // underflow -> huge number
let total = a + b;                       // overflow -> wraps to small number

// RIGHT: checked math, propagate the error
let remaining = balance.checked_sub(amount).ok_or(MyError::Underflow)?;
let total = a.checked_add(b).ok_or(MyError::Overflow)?;
```

Use `checked_add/sub/mul/div`, or `saturating_*` where saturation is the correct semantic, or the `u128`/`u256` widening pattern for intermediate products. Enable `overflow-checks = true` in the program's release profile as defense in depth, but do not rely on it alone; explicit checked math documents intent and survives profile changes.

Clippy lint `clippy::arithmetic_side_effects` flags raw arithmetic. Treat every raw `+ - * /` on a balance, amount, or supply as a finding until proven safe.

## Division: truncation and order of operations

Integer division truncates toward zero. The order of multiply and divide changes the result.

```rust
// WRONG: divides first, loses precision, can become 0
let fee = (amount / 10_000) * fee_bps;

// RIGHT: multiply before divide, widen to avoid overflow on the product
let fee = (amount as u128 * fee_bps as u128 / 10_000) as u64;
```

Always multiply before dividing (within a safe width). Check that an intermediate product cannot overflow the type; widen to `u128` for the multiply, narrow back after the divide with a checked cast.

## Rounding direction

Every division has a rounding direction. The protocol must round in its own favor for protocol-owned quantities, never in a way an attacker can farm.

Classic exploit shape: a deposit/withdraw or share/asset conversion that rounds the user's credit UP and the user's debit DOWN. Repeated, this mints value from rounding dust.

```
Mint shares on deposit  -> round DOWN (user gets no more than earned)
Burn shares on withdraw -> round UP   (user pays at least what is owed)
```

Review rule: for every conversion (assets<->shares, collateral<->debt, price*size), state the intended rounding direction and confirm the code rounds that way. A symmetric round (both directions floor) often leaks value to the attacker. The "first depositor / share inflation" attack on vaults is a rounding-plus-empty-pool bug; check that the first deposit cannot be manipulated to skew the share price.

## Precision and scaling

Mixing tokens with different decimals, or applying a price with a fixed-point scale, requires consistent scaling.

- Normalize amounts to a common scale before comparing or summing across mints with different `decimals`.
- A price expressed with an exponent (Pyth prices carry an `expo`) must be scaled by that exponent, not used raw. See oracles-and-tokens.md.
- Track the fixed-point scale (e.g. 1e6, 1e9, 1e18-equivalent in u128) explicitly and consistently. A mismatched scale is off by orders of magnitude.

## Casts

`as` casts in Rust silently truncate. `u128 as u64` drops the high bits. `i64 as u64` reinterprets a negative as a huge positive.

```rust
// WRONG: silent truncation / sign flip
let amt = big_u128 as u64;
let price = signed_price as u64;   // negative -> enormous

// RIGHT: checked conversion
let amt = u64::try_from(big_u128).map_err(|_| MyError::Overflow)?;
require!(signed_price >= 0, MyError::NegativePrice);
let price = signed_price as u64;
```

Audit every `as` cast that narrows a width or crosses signedness, especially on amounts and prices.

## Specific high-risk spots

- Fee and interest accrual loops (compounding error, truncation to zero on small amounts)
- Liquidation and collateral math (rounding decides who eats the bad debt)
- AMM/LP invariants (the constant-product or stableswap invariant must hold across the op; check it explicitly)
- Reward-per-share accumulators (precision loss accumulates over many users)
- Slippage and min-out checks (must be enforced AFTER the real output is computed, not bypassed)

## Arithmetic checklist

- [ ] No raw `+ - * /` on balances/amounts/supply; all use checked or saturating math
- [ ] `overflow-checks = true` in the release profile (defense in depth)
- [ ] Multiply-before-divide, with widening (u128) to prevent product overflow
- [ ] Every conversion's rounding direction is stated and favors the protocol
- [ ] First-depositor / share-inflation case is handled
- [ ] Amounts across different-decimal mints are normalized to a common scale
- [ ] Prices are scaled by their exponent, not used raw
- [ ] Every narrowing / sign-crossing `as` cast is replaced with a checked conversion or guarded
- [ ] Protocol invariants (conservation, AMM curve) are asserted within the instruction
