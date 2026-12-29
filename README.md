# Vault Math

Seven Solidity libraries for the arithmetic used by YieldNest vaults. All functions are `internal pure`. Callers supply rates, totals and fee policy. The libraries read no storage and make no external calls.

| Library | Functions | Units |
|---|---|---|
| [AssetMath](src/AssetMath.sol) | `toBase`, `fromBase`, `scaleDecimals` | Raw base units per whole asset |
| [ShareMath](src/ShareMath.sol) | `toShares`, `toAssets`, `pricePerShare` | Raw shares and base units |
| [ConversionMath](src/ConversionMath.sol) | `convertToAssets`, `convertToShares` | Raw assets and shares, with intermediate base units for conversions |
| [FeeMath](src/FeeMath.sol) | `feeOnRaw`, `feeOnTotal` | Withdrawal rate / scale, e.g. 1e6 / 1e8 = 1% |
| [DilutionMath](src/DilutionMath.sol) | `sharesToMint`, `performanceFeeShares` | Performance rate / scale, e.g. 1e17 / 1e18 = 10% |
| [InterestMath](src/InterestMath.sol) | `simpleInterest`, `compoundInterest`, `continuousInterest`, `continuousInterestFromAccumulator` | Interest in principal units, annual rate / scale |
| [RateMath](src/RateMath.sol) | `lowerBound`, `upperBound`, `relativeChange`, `annualizedReturn`, `ratePerSecond` | Bounds in input units, scaled ratios and scaled token flows |

[Formula sources](docs/sources.md) map the helpers to the contracts that use the corresponding calculations.
[Proposed formulas](docs/proposed-formulas.md) compare five candidates for future helpers across vault protocols.

## Quote a USDC deposit

For a vault with 1,200 base tokens and 1,000 shares, both with 18 decimals, assume one USDC is worth one base token. A deposit of 100 USDC quotes 83.333333333333333333 shares.

```solidity
import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";
import {ConversionMath} from "./src/ConversionMath.sol";

function quote() pure returns (uint256 shares, uint256 usdc) {
    ConversionMath.Params memory p = ConversionMath.Params({
        totalBaseAssets: 1200e18,
        totalSupply: 1000e18,
        rate: 1e18,
        assetDecimals: 6,
        virtualAssets: 1,
        virtualShares: 1
    });
    (shares,) = ConversionMath.convertToShares(100e6, p, Math.Rounding.Floor);
    (usdc,) = ConversionMath.convertToAssets(shares, p, Math.Rounding.Floor); // 99.999999 USDC
}
```

[Tests](test/VaultMath.t.sol) cover this example and compare the calculations against independent integer expressions. [Formula notes](docs/formulas.md) explain rounding, limits and integration choices.

## Run locally

```sh
git submodule update --init
forge fmt --check
forge test
```

The project pins Solidity 0.8.24, OpenZeppelin Contracts 5.0.2 and Solady at `258f67c` for `powWad` and `expWad`. Use the same OpenZeppelin import mapping for the libraries and the caller so Solidity resolves `Math.Rounding` to the same type.

This first version has no production integration or independent audit.
