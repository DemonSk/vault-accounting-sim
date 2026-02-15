# Vault Accounting Simulator (EVM, Hardhat)

## What it is
A minimal EVM vault + accountant simulation focused on **share accounting, exchange‑rate updates, and rounding edge cases**. It models how shares are minted/burned against an asset token as the exchange rate increases, and includes invariants that catch accounting drift.

## How to run
```bash
npm install
npm test
```

## What’s inside
- **MockToken**: 6‑decimals ERC‑20‑like asset.
- **RateAccountant**: Tracks a 1e6‑precision exchange rate with min delay + max change limits + fees.
- **Vault**: Issues shares on deposit, burns on withdraw/redeem, uses rate math with rounding.
- **DelayedWithdraw**: Queues shares for a delayed exit window.

## Tests included
- Deposits at base rate
- Rate increases reduce share minting
- Withdraw rounds up shares (protects vault)
- Redeem deterministic conversion
- Delayed withdraw queue (request + complete)
- Fees applied on rate increase
- Invariants:
  - totalSupply equals sum of balances
  - total assets >= sum of redeemable assets
- Rate update guardrails (no decrease, no oversized jump)

## Notes / Ideas to extend
- Add fee recipient accounting (mint fee shares)
- Add partial withdraw requests + cancellation
- Add richer fuzzing (multiple users, random rates)
