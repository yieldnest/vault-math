# Proposed vault math formulas

These six candidates are research notes. The names below describe possible helpers. See [Formula notes](formulas.md) for the current libraries.

Rates use a positive scale `D`, so `r / D` is the rate as a fraction. Amounts and shares are raw integers. The expressions describe the intended arithmetic and rounding. An implementation must also handle intermediate overflow.

## Continuous interest

`continuousInterest(principal, rate, elapsed, year, rateScale)`

For principal `B`, continuously compounded annual rate `r / D`, elapsed time `t` and year length `Y > 0`, interest alone is

```text
B × (exp((r / D) × (t / Y)) − 1)
```

Use the same time units for `t` and `Y`. For a constant principal and varying rates, sum each interval's rate × time contribution before exponentiating. At a 10% continuous rate, 1,000 earns about 105.17 in one year. The existing `InterestMath.compoundInterest` takes effective APY, so a 10% input there earns about 100.

[IPOR InterestRates](https://github.com/IPOR-Labs/ipor-protocol/blob/434327d363f237dbf628f45cdb7709ab929f4a30/contracts/libraries/math/InterestRates.sol#L16-L72) accepts an accumulated rate-time product. A fixed-point implementation would need explicit exponent limits and an approximation tolerance.

## Fixed management fee

`fixedManagementFee(supply, ratePerSecond, elapsedSeconds, rateScale)`

[Makina WatermarkFeeManager](https://github.com/MakinaHQ/makina-periphery/blob/2f8460c48332e3ef5a1b4417af10b394d5b2d2fc/src/fee-managers/WatermarkFeeManager.sol#L152-L166) calculates the fee in shares. The rate is a fraction of supply per second. When the security module participates, its rate is added to the management rate before rounding.

```text
feeShares = floor(supply × ratePerSecond × elapsedSeconds / D)
```

For 1,000,000 shares, a rate of 2 per 1,000,000 per second and 60 seconds, the fee is 120 shares. This is linear accrual. The same arithmetic fits `InterestMath.simpleInterest` with a time denominator of one second. A dedicated helper would mainly clarify units.

## High-water-mark performance fee

Let `P` be the current price per share, `H` an initialized high-water mark in the same units, and `S` pre-mint supply. If `P ≤ H`, the fee is zero. Otherwise set `q = (P − H) × r`.

| Convention | Fee shares |
|---|---|
| [Makina, priced before minting](https://github.com/MakinaHQ/makina-periphery/blob/2f8460c48332e3ef5a1b4417af10b394d5b2d2fc/src/fee-managers/WatermarkFeeManager.sol#L168-L193) | `floor(S × q / (P × D))` |
| [IPOR, adjusted for dilution](https://github.com/IPOR-Labs/ipor-fusion/blob/1613789c4d6a339a51dea6cf3138ca744995b82e/contracts/managers/fee/FeeManager.sol#L661-L693) | `floor(S × q / (P × D − q))` |

For 1,000 shares, a price of 120, a watermark of 100 and a fee of 20%, Makina's formula mints 33 shares and IPOR's mints 34. IPOR accounts for the lower share price after the mint. Its denominator must remain positive.

Keep watermark initialization, resets and updates with the caller. Preserve the chosen convention when comparing quotes. Rounding the gain into asset units first can change the result.

## Gross amount from a target net amount

`grossFromNet(net, rate, rateScale)`

When the fee is a percentage of the gross amount, require `0 ≤ r < D`. For a forward calculation that rounds net proceeds down, the inverse gives the smallest gross amount that delivers at least the target.

```text
net   = floor(gross × (D − r) / D)
gross = ceil(net × D / (D − r))
fee   = gross − net
```

To deliver 90 after a 10% fee on gross, charge 100. Adding `FeeMath.feeOnRaw(90, 10, 100)` instead gives 99 because that helper charges 10% of the net amount. If a protocol floors the fee itself, the inverse above can overquote by a raw unit or more.

[IPOR PlasmaVaultFeesLib](https://github.com/IPOR-Labs/ipor-fusion/blob/1613789c4d6a339a51dea6cf3138ca744995b82e/contracts/vaults/lib/PlasmaVaultFeesLib.sol#L169-L204) calculates gross amounts and fee shares. [Lagoon FeeLib](https://github.com/hopperlabsxyz/lagoon-v0/blob/eaf5681d10379f3a72634ef2a9a78f0a16cba2b6/src/v1.0.0/libraries/FeeLib.sol#L84-L102) subtracts the target to return only the fee.

## Weighted average

`weightedAverage(valueA, weightA, valueB, weightB)`

For nonnegative weights with a positive sum, round once after combining both contributions.

```text
floor((valueA × weightA + valueB × weightB) / (weightA + weightB))
```

[Yearn Tokenized Strategy](https://github.com/yearn/tokenized-strategy/blob/9b7a1811d8e63e28fc59f54aa0c1f98e6b2e307a/src/TokenizedStrategy.sol#L1475-L1506) and [Vault V3](https://github.com/yearn/yearn-vaults-v3/blob/f449264ff4f8bebe9a6bf72e43095304fdf101b8/contracts/VaultV3.vy#L1320-L1339) weight unlock durations by locked shares. If 100 existing shares have two days left and 200 new shares lock for eight days, the combined duration is six days. Exclude shares already unlocked.

For `valueA ≤ valueB`, an equivalent expression is `valueA + floor((valueB − valueA) × weightB / (weightA + weightB))`. This form allows one full-precision mulDiv if the weight sum fits.

## Relative tolerance

`withinRelativeTolerance(a, b, tolerance, rateScale)`

[Veda DelayedWithdraw](https://github.com/Se7en-Seas/boring-vault/blob/0e23e7fd3a9a7735bd3fea61dd33c1700e75c528/src/base/Roles/DelayedWithdraw.sol#L468-L497) compares the request and settlement rates against the smaller rate. Both rates must use the same units.

```text
low  = min(a, b)
high = max(a, b)
pass = high − low ≤ floor(low × tolerance / D)
```

At 5% tolerance, 100 and 105 pass in either order. 100 and 106 fail. A zero paired with a positive rate fails, while two zeros pass this arithmetic check. Callers should reject zero prices separately when invalid.

Unlike `RateMath.relativeChange`, which uses the first argument as the reference, this test is symmetric. Comparing the gap directly avoids rounding a slightly excessive deviation down to the allowed threshold.
