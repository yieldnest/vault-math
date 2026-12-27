// SPDX-License-Identifier: BSD-3-Clause
pragma solidity ^0.8.24;

import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";

/// @notice Withdrawal fees expressed as rate / scale.
library FeeMath {
    error InvalidFee(uint256 rate, uint256 scale);

    function validateFee(uint256 rate, uint256 scale) internal pure {
        if (scale == 0 || rate > scale) revert InvalidFee(rate, scale);
    }

    /// @notice Fee added to the requested net withdrawal before calculating shares to burn.
    function feeOnRaw(uint256 netAssets, uint256 rate, uint256 scale) internal pure returns (uint256) {
        validateFee(rate, scale);
        return Math.mulDiv(netAssets, rate, scale, Math.Rounding.Ceil);
    }

    /// @notice Fee deducted from gross redemption proceeds. The sum of scale and rate must fit in uint256.
    function feeOnTotal(uint256 grossAssets, uint256 rate, uint256 scale) internal pure returns (uint256) {
        validateFee(rate, scale);
        return Math.mulDiv(grossAssets, rate, scale + rate, Math.Rounding.Ceil);
    }
}
