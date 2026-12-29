// SPDX-License-Identifier: BSD-3-Clause
pragma solidity ^0.8.24;

import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";

import {FeeMath} from "./FeeMath.sol";

/// @notice Convert fee value into newly issued shares while accounting for dilution.
library DilutionMath {
    error FeesExceedOrEqualAssets();

    /// @notice Calculate the share issuance that gives the fee recipient a claim on the fee after dilution.
    /// @dev Uses actual balances without virtual offsets. A zero fee returns zero.
    /// @param feeAssets Fee in raw base units. A positive fee must be less than totalBaseAssets.
    /// @param totalBaseAssets Accounted assets in raw base units, including the fee.
    /// @param totalSupply Raw share supply before the fee mint.
    /// @return Raw fee shares to mint, rounded down.
    function sharesToMint(uint256 feeAssets, uint256 totalBaseAssets, uint256 totalSupply)
        internal
        pure
        returns (uint256)
    {
        if (feeAssets == 0) return 0;
        if (feeAssets >= totalBaseAssets) revert FeesExceedOrEqualAssets();
        return Math.mulDiv(feeAssets, totalSupply, totalBaseAssets - feeAssets);
    }

    /// @notice Calculate the shares owed for a performance fee on eligible yield.
    /// @dev Round the asset fee down before calculating dilution. A positive fee must be less than totalBaseAssets.
    /// @param eligibleYield Gain subject to the fee in raw base units, excluding principal flows.
    /// @param rate Fee numerator, e.g. 1000 for 10% when scale is 10_000.
    /// @param scale Positive value representing 100%. The rate must not exceed this value.
    /// @param totalBaseAssets Raw base assets after recognizing the gain, including the fee.
    /// @param totalSupply Raw share supply before the fee mint.
    /// @return Raw performance fee shares to mint, rounded down.
    function performanceFeeShares(
        uint256 eligibleYield,
        uint256 rate,
        uint256 scale,
        uint256 totalBaseAssets,
        uint256 totalSupply
    ) internal pure returns (uint256) {
        FeeMath.validateFee(rate, scale);
        uint256 feeAssets = Math.mulDiv(eligibleYield, rate, scale);
        return sharesToMint(feeAssets, totalBaseAssets, totalSupply);
    }
}
