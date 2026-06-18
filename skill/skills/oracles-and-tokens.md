# Oracles and Tokens

Two external surfaces account for a large share of Solana DeFi losses: price oracles (manipulation, stale data) and the token program (assuming classic SPL-Token when a Token-2022 mint behaves differently).

## Part A: Oracles

Oracle bugs come in two flavors: using data that is stale or wide (a freshness/confidence failure) and using a price an attacker can move within the transaction (a manipulation failure).

### Pyth (pull oracle)

As of 2026 Pyth on Solana is a PULL oracle. The old push oracle was decommissioned (June 2024). On-chain programs read a posted price update using `pyth-solana-receiver-sdk` (not the legacy `pyth-sdk-solana` push interface).

Required checks:

```rust
// Enforce staleness: reject prices older than `maximum_age` seconds
let price = price_update.get_price_no_older_than(
    &Clock::get()?,
    maximum_age,   // e.g. 60 seconds, choose per use case
    &feed_id,
)?;

// Enforce confidence: reject when the confidence interval is too wide
// price.conf is the 1-sigma interval; reject if conf/price exceeds a bound
require!(
    (price.conf as u128) * MAX_CONF_DEN <= (price.price.unsigned_abs() as u128) * MAX_CONF_NUM,
    MyError::PriceTooUncertain
);

// Scale by the exponent; never use price.price raw
// real_price = price.price * 10^price.expo
```

Findings to flag:
- `get_price_unchecked()` or any path that skips the staleness check
- No confidence/conf-interval check (a wide band means the oracle is unsure; trading on it is unsafe)
- Using the raw `price` field without applying `expo`
- The legacy push-oracle account type / `pyth-sdk-solana` `SolanaPriceAccount` (deprecated interface)
- Trusting that the right feed was passed: verify `feed_id` matches the asset, and that the price-update account is owned by the Pyth receiver program

### Switchboard (on-demand)

As of 2026 Switchboard on Solana uses the on-demand model (`switchboard-on-demand`), pulled per request. Staleness is checked in SLOTS, not timestamps.

```rust
// max_stale_slots and min_samples enforce freshness and sample count
let value = feed.get_value(&Clock::get()?, max_stale_slots, min_samples, /* ... */)?;
```

Flag: missing `max_stale_slots` bound, missing `min_samples`, or not verifying the feed account is the expected one owned by the Switchboard program.

### Manipulation resistance (any oracle)

Freshness is not enough. Mango Markets (Oct 2022, ~$114M) used a FRESH price that the attacker had pushed up with their own trades on a thin market, then borrowed against the inflated collateral. Loopscale (Apr 2025, ~$5.8M) mispriced exotic collateral with custom internal logic.

Review questions:
- Can an attacker move the price source within one transaction or a short window (thin market, single-venue oracle)? Prefer aggregated/TWAP-style sources and depth-aware pricing for collateral.
- Is the SAME price used for both opening and the immediate close/liquidation it enables? Single-block manipulation thrives there.
- Is custom/internal pricing (LP token, PT/YT, wrapper) validated against an independent source and bounded?
- Are oracle failures handled safely (pause, reject) rather than defaulting to a stale or zero price?

## Part B: Tokens

### Never assume the token program

There are two token programs. Classic SPL-Token (`TokenkegQfeZyiNwAJbNbGKPFXCWuBvf9Ss623VQ5DA`) and Token-2022 / Token Extensions (`TokenzQdBNbLqP5VEhdkAS6EPFLC1PHnBqCXEpPxuEb`). A program that hardcodes the classic id, or assumes classic transfer semantics, breaks or is exploitable when handed a Token-2022 mint.

Check: does the program verify which token program owns the mint/account and route CPIs to THAT program (Anchor: `InterfaceAccount` + `token_program` constraint), or does it hardcode one? Hardcoding may be a deliberate allowlist (fine, if intentional) or a latent bug.

### Token-2022 extension footguns

Token-2022 mints can carry extensions that change behavior a classic-token-assuming program does not expect. Review which extensions a mint may have and whether the program's accounting survives them:

| Extension | Why it breaks naive code |
|-----------|--------------------------|
| Transfer Fee | Fee is taken from the transferred amount; the recipient receives LESS than `amount`. Vaults/escrows that credit `amount` over-credit. Read the post-transfer balance, do not assume `amount` arrived. |
| Transfer Hook | Arbitrary program runs on every transfer. A malicious mint can run code during your transfer. Only accept mints/hooks you trust; validate the hook program. |
| Permanent Delegate | The mint defines an authority that can transfer/burn from ANY account holding that mint. A protocol vault holding such a token can be drained by that delegate at will. Detect and reject (or explicitly trust) mints with a permanent delegate. |
| Default Account State (frozen) | New token accounts may start FROZEN. Transfer logic assuming active accounts fails. |
| Mint Close Authority | The mint can be closed and re-created, enabling reinitialization tricks. |
| Non-Transferable | "Soulbound"; transfers fail. Code expecting movability breaks. |
| Confidential Transfer | Amounts are hidden; balance reads differ from classic expectations. |
| Interest-Bearing | Displayed balance accrues; raw stored amount differs from UI amount. |

The two that most often enable theft against an unaware protocol: Transfer Fee (over-crediting) and Permanent Delegate (silent drain). Both should be detected and either rejected or explicitly handled.

### Classic SPL-Token pitfalls (still apply)

- Mint authority / freeze authority: if a mint still has a live mint authority, supply is not fixed; collateral can be inflated. If it has a freeze authority, positions can be frozen. Check whether the protocol requires these to be revoked.
- Account owner: a token account's `owner` field (the wallet) versus the account's program-owner (the token program). Check both; do not confuse them.
- Decimals: see arithmetic-and-precision.md for cross-decimal normalization.

## Oracles and tokens checklist

- [ ] Pyth: staleness enforced via `get_price_no_older_than`; no `get_price_unchecked`
- [ ] Pyth: confidence interval bounded; price scaled by `expo`; feed id and account owner verified
- [ ] Switchboard: `max_stale_slots` and `min_samples` enforced; feed account verified
- [ ] Price source is manipulation-resistant for the value at stake (TWAP/aggregation/depth where needed)
- [ ] Same-block open-then-exploit using one price is not profitable
- [ ] Token program is verified per mint, not hardcoded by accident (Token-2022 in scope?)
- [ ] Transfer Fee mints: program reads actual received amount, does not assume `amount`
- [ ] Permanent Delegate mints: detected and rejected or explicitly trusted
- [ ] Transfer Hook mints: hook program validated or untrusted mints rejected
- [ ] Frozen / non-transferable / mint-close-authority cases handled
- [ ] Mint/freeze authority expectations (revoked?) match protocol assumptions
