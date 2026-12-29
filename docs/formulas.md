# Formula notes

## Asset and share conversions

Let `U = 10 ** assetDecimals`, `R` be the rate in base units per whole asset, `A` total base assets and `S` share supply. Amounts are raw integers. Round each step independently.

| Calculation | Formula |
|---|---|
| Asset to base | `assets × R / U` |
| Base to asset | `base × U / R` |
| Base to shares | `base × (S + virtualShares) / (A + virtualAssets)` |
| Shares to base | `shares × (A + virtualAssets) / (S + virtualShares)` |

Pass `virtualAssets` in raw base units and `virtualShares` in raw share units. Use the same pair for both conversions and `pricePerShare`, which rounds down. YieldNest uses `(1, 1)`. With a six-decimal base and eighteen-decimal shares, `(1, 1e12)` gives one whole share per whole base token at initialization.

Each adjusted total must fit in uint256. Zero offsets are allowed, but conversion reverts if the adjusted denominator is zero. Callers using `(0, 0)` must handle an empty vault separately.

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

## Interest and rates

Use a positive rate scale `D` and a positive year length `Y` in the same units as elapsed time `t`. All interest helpers return the gain on a constant principal `P`. Split periods at principal changes. Rates may exceed 100%.

| Function | Calculation |
|---|---|
| `simpleInterest(P, r, t, Y, D, rounding)` | `P × r × t / (Y × D)`, rounded once as requested |
| `compoundInterest(P, r, t, Y, D)` | Approximately `P × ((1 + r / D) ^ (t / Y) − 1)` |
| `continuousInterest(P, r, t, Y, D)` | Approximately `P × (exp(r × t / (D × Y)) − 1)` |
| `continuousInterestFromAccumulator(P, sum, Y, D)` | Approximately `P × (exp(sum / (D × Y)) − 1)`, where `sum = Σ(rate × elapsed)` |
| `lowerBound(value, margin, D)` | `ceil(value × (D − margin) / D)` |
| `upperBound(value, margin, D)` | `floor(value × (D + margin) / D)` |
| `relativeChange(a, b, D)` | `floor(abs(b − a) × D / a)` |
| `annualizedReturn(a, b, t, Y, D)` | `floor((b − a) × Y × D / (a × t))` |
| `ratePerSecond(amount, seconds, tokenUnit, rateScale)` | `floor(amount × rateScale / (seconds × tokenUnit))` |

For `simpleInterest`, pass `Math.Rounding.Floor` to preserve the original behavior. A 5% change on 101 raw units is 5.05. For a maximum gain, add 5 (Floor) to get an upper bound of 106. For a minimum gain, add 6 (Ceil) to get a lower bound of 107. For a maximum loss, subtract 5 (Floor) to get a lower bound of 96.

Bounds are inclusive and round inward. With a 5% margin, `lowerBound(101, 500, 1e4)` returns 96 and `upperBound(101, 500, 1e4)` returns 106. Pass separate margins for asymmetric limits. The lower margin cannot exceed 100%. The upper margin can exceed 100% if the result fits in uint256. Both helpers floor the absolute margin before subtracting or adding it.

Both change calculations require a positive starting value. Relative change returns the magnitude in either direction. Annualization requires a nonnegative gain and positive elapsed time. It keeps the full change until division. For a stream, pass a positive duration, a positive rate scale and the raw units per whole token, e.g. `1e6` for USDC.

Compound interest floors the rate and exponent to 18 decimals before calling Solady's `powWad`. The power is approximate and can err in either direction. Growth at or below one returns zero. The final multiplication rounds down. Very small rates or time fractions can disappear at this precision.

Products computed outside `mulDiv` must fit in uint256, including `r × t`, `Y × D`, `a × t` and `seconds × tokenUnit` where used. Compound inputs must fit Solady's signed fixed-point domain. Extreme inputs can revert. See [formula sources](sources.md) for the corresponding caller checks and conventions.

### Continuous interest and changing rates

Use `continuousInterest` for one annual continuous rate. At 10% for one year, 1,000 earns about 105.17. A 10% effective APY earns 100. For the same growth curve, the continuous rate as a fraction is `ln(1 + APY)`, or about 9.531% for a 10% APY.

For changing rates, add each previous rate times the duration it was in effect. Use one rate scale and year convention throughout. Include the time since the last update when settling. For a running index, use the difference between the current index and the index at entry or last settlement. Settle before changing the principal.

```solidity
// 5% for 10 days, 8% for 20 days and 12% for 30 days, in basis points.
uint256 rateTime = 500 * 10 days + 800 * 20 days + 1200 * 30 days;
uint256 gain = InterestMath.continuousInterestFromAccumulator(1000e6, rateTime, 365 days, 1e4);
// 15_739012 raw units, or 15.739012 tokens with six decimals.
```

The caller stores the accumulated value. The library floors the combined exponent to 18 decimals once, evaluates `expWad` once and rounds the final gain down to raw units. The exponential approximation can err in either direction. The accumulator and `D × Y` must fit in uint256. The pinned Solady implementation reverts for a scaled exponent of `135305999368893231589` or higher.
