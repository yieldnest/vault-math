// SPDX-License-Identifier: BSD-3-Clause
pragma solidity ^0.8.24;

import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";

/// @notice Convert fee value into newly issued shares while accounting for dilution.
library DilutionMath {
    uint256 internal constant PERFORMANCE_FEE_SCALE = 1e18;

    error InvalidPerformanceFee(uint256 rate);
    error FeesExceedOrEqualAssets();

    /// @param feeAssets Fee in base units, already included in totalBaseAssets.
    /// @param totalSupply Supply before fee shares are minted.
    function sharesToMint(uint256 feeAssets, uint256 totalBaseAssets, uint256 totalSupply)
        internal
        pure
        returns (uint256)
    {
        if (feeAssets == 0) return 0;
        if (feeAssets >= totalBaseAssets) revert FeesExceedOrEqualAssets();
        return Math.mulDiv(feeAssets, totalSupply, totalBaseAssets - feeAssets);
    }

    /// @notice Caller supplies fee-eligible yield excluding principal flows. A rate of 1e17 means 10%.
    function performanceFeeShares(uint256 eligibleYield, uint256 rate, uint256 totalBaseAssets, uint256 totalSupply)
        internal
        pure
        returns (uint256)
    {
        if (rate > PERFORMANCE_FEE_SCALE) revert InvalidPerformanceFee(rate);
        uint256 feeAssets = Math.mulDiv(eligibleYield, rate, PERFORMANCE_FEE_SCALE);
        return sharesToMint(feeAssets, totalBaseAssets, totalSupply);
    }
}
