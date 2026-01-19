## Stacked (Clarity)

This is a Clarinet project with a yield-token contract that mints an SIP-010 fungible token representing claims on a future reward pool and a local SIP-010 trait definition used for checks.

## Contracts

- `contracts/stacked.clar`: Implements the yield token, deposit lifecycle, reward pool configuration, and claim payout logic. It also implements the SIP-010 FT interface for the yield token.
- `contracts/sip-010-trait-ft-standard.clar`: Local SIP-010 trait definition used by `stacked.clar`.

## Key functions

- `tokenize-yield(amount-stx)`: Transfers STX to the contract and mints `yield-btc-cycle-50` 1:1.
- `close-deposits`: Closes deposits and snapshots total supply for claims.
- `set-reward-pool(amount)`: Sets the reward pool amount after deposits are closed.
- `set-claim-open-height(burn-height)`: Sets when claims can start (burn block height).
- `claim-rewards(token-amount, token-contract)`: Burns yield tokens and transfers payout via the configured SIP-010 token contract.

## Admin functions and config

Owner-only calls in `contracts/stacked.clar`:

- `transfer-ownership(new-owner)`
- `set-paused(state)`
- `set-deposit-cap(cap)` (optional cap)
- `set-pool-operator(operator)` (stored but not enforced yet)
- `set-sbtc-token(token-contract)` (stores the contract principal for claims)
- `close-deposits` (locks deposits and snapshots total supply)
- `set-reward-pool(amount)` (only after deposits close, only before any claims)
- `set-claim-open-height(burn-height)` (only after deposits close)

## Claim flow (current behavior)

1) Owner sets the sBTC token contract via `set-sbtc-token`.
2) Users call `tokenize-yield` to deposit STX and mint yield tokens.
3) Owner calls `close-deposits` to snapshot supply.
4) Owner calls `set-reward-pool` and `set-claim-open-height`.
5) Users call `claim-rewards(token-amount, token-contract)` after the burn height.

Payout uses integer division: `token-amount * reward-pool / supply-snapshot`. Any remainder stays unclaimed in the contract state.

## Token metadata

- Name: `Yield BTC Cycle 50`
- Symbol: `yBTC50`
- Decimals: `6`

## Notes

- The SIP-010 trait is defined locally in `contracts/sip-010-trait-ft-standard.clar`.
- There is no stacking delegation logic or sBTC contract implementation included in this repo.

## Local development

Run a contract check:

```bash
clarinet check
```
