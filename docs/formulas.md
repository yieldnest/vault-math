# Formula notes

## Asset and share conversions

Let `U = 10 ** assetDecimals`, `R` be the rate in base units per whole asset, `A` total base assets and `S` share supply. Amounts are raw integers. Round each step independently.

| Calculation | Formula |
|---|---|
| Asset to base | `assets × R / U` |
| Base to asset | `base × U / R` |
| Base to shares | `base × (S + 1) / (A + 1)` |
| Shares to base | `shares × (A + 1) / (S + 1)` |

The virtual offsets assume a one-to-one initial ratio of raw shares to raw base units. Both totals must leave room for adding one. `pricePerShare` quotes a whole share with these offsets and rounds down. A vault with another offset policy needs its own conversion.

| Operation | Order | Rounding |
|---|---|---|
| Deposit | Asset → base → shares | Floor both |
| Mint | Shares → base → asset | Ceil both |
| Withdraw | Add fee to net assets → base → shares | Ceil both |
| Redeem | Shares → base → gross assets, then deduct fee | Floor both conversions |

A positive deposit can round to zero shares. The caller sets minimum output requirements. The caller also validates rate sources and freshness. As in the vault, a zero rate produces zero in `toBase`. The inverse reverts with `ZeroRate`. Decimal powers above 77 and results exceeding uint256 revert.

## Withdrawal fees

Let `D` be the caller-supplied positive scale and `r` be the withdrawal fee rate in [0, D]. Both calculations round up.

- `feeOnRaw(net, r, D) = ceil(net × r / D)`
- `feeOnTotal(gross, r, D) = ceil(gross × r / (D + r))`

For net 100 and a 1% fee, the gross amount is 101. Redeeming 101 gross incurs a fee of 1. Both helpers enforce the rate range. For `feeOnTotal`, `D + r` must fit in uint256.

## Fee shares

The caller determines eligible yield. A change in the accounting baseline or a principal deposit must be excluded before calling the library.

1. Compute `F = floor(eligibleYield × performanceRate / scale)`. Pass a positive scale immediately after the rate in `performanceFeeShares`. The rate cannot exceed the scale.
2. With post-yield assets A including F and pre-mint supply S, mint `floor(F × S / (A − F))` shares. This solves for the fee recipient's share of the enlarged supply. No virtual offsets apply.

Zero fee returns zero. A positive fee at least as large as A reverts. The library uses full-precision multiplication and division for the fee calculation, so an intermediate product can exceed uint256 when the final value fits. The original hook's checked multiplication would revert in that case.
