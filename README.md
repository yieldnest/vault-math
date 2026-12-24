# Vault Math

Four Solidity libraries for the arithmetic used by YieldNest vaults. All functions are `internal pure`. Callers supply rates, totals and fee policy. The libraries read no storage and make no external calls.

| Library | Functions | Units |
|---|---|---|
| [AssetMath](src/AssetMath.sol) | `toBase`, `fromBase`, `scaleDecimals` | Raw base units per whole asset |
| [ShareMath](src/ShareMath.sol) | `toShares`, `toAssets`, `pricePerShare` | Raw shares and base units |
| [FeeMath](src/FeeMath.sol) | `feeOnRaw`, `feeOnTotal` | Withdrawal rate of 1e6 means 1% |
| [DilutionMath](src/DilutionMath.sol) | `sharesToMint`, `performanceFeeShares` | Performance rate of 1e17 means 10% |

## Quote a USDC deposit

For a vault with 1,200 base tokens and 1,000 shares, both with 18 decimals, assume one USDC is worth one base token. A deposit of 100 USDC quotes 83.333333333333333333 shares.

```solidity
import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";
import {AssetMath} from "./src/AssetMath.sol";
import {ShareMath} from "./src/ShareMath.sol";

function quote() pure returns (uint256 shares, uint256 usdc) {
    Math.Rounding down = Math.Rounding.Floor;
    uint256 base = AssetMath.toBase(100e6, 1e18, 6, down);
    shares = ShareMath.toShares(base, 1200e18, 1000e18, down);

    // Reverse quote at the same snapshot, before fees.
    uint256 backing = ShareMath.toAssets(shares, 1200e18, 1000e18, down);
    usdc = AssetMath.fromBase(backing, 1e18, 6, down); // 99.999999 USDC
}
```

[Tests](test/VaultMath.t.sol) cover this example and compare the calculations against independent integer expressions. [Formula notes](docs/formulas.md) explain rounding, limits and integration choices.

## Run locally

```sh
git submodule update --init
forge fmt --check
forge test
```

The project pins Solidity 0.8.24 and OpenZeppelin Contracts 5.0.2. Use the same OpenZeppelin import mapping for the libraries and the caller so Solidity resolves `Math.Rounding` to the same type.

This first version has no production integration or independent audit.
