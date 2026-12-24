// SPDX-License-Identifier: BSD-3-Clause
pragma solidity ^0.8.24;

import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";

/// @notice YieldNest withdrawal fees. A rate of 1e6 means 1%.
library FeeMath {
    uint256 internal constant BASIS_POINT_SCALE = 1e8;

    error InvalidWithdrawalFee(uint256 rate);

    /// @notice Fee added to the requested net withdrawal before calculating shares to burn.
    function feeOnRaw(uint256 netAssets, uint256 rate) internal pure returns (uint256) {
        if (rate > BASIS_POINT_SCALE) revert InvalidWithdrawalFee(rate);
        return Math.mulDiv(netAssets, rate, BASIS_POINT_SCALE, Math.Rounding.Ceil);
    }

    /// @notice Fee deducted from gross redemption proceeds.
    function feeOnTotal(uint256 grossAssets, uint256 rate) internal pure returns (uint256) {
        if (rate > BASIS_POINT_SCALE) revert InvalidWithdrawalFee(rate);
        return Math.mulDiv(grossAssets, rate, BASIS_POINT_SCALE + rate, Math.Rounding.Ceil);
    }
}
