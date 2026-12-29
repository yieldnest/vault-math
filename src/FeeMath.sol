// SPDX-License-Identifier: BSD-3-Clause
pragma solidity ^0.8.24;

import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";

/// @notice Withdrawal fees expressed as rate / scale.
library FeeMath {
    error InvalidFee(uint256 rate, uint256 scale);

    /// @notice Revert with InvalidFee if the scale is zero or the fee exceeds 100%.
    /// @param rate Fee numerator, from zero through scale inclusive.
    /// @param scale Positive denominator representing 100%.
    function validateFee(uint256 rate, uint256 scale) internal pure {
        if (scale == 0 || rate > scale) revert InvalidFee(rate, scale);
    }

    /// @notice Calculate the fee to add before converting a net withdrawal to shares.
    /// @param netAssets Raw asset units requested by the receiver.
    /// @param rate Fee charged on the net amount, e.g. 100 for 1% when scale is 10_000.
    /// @param scale Positive value representing 100%. The rate must not exceed this value.
    /// @return Fee in raw asset units, rounded up.
    function feeOnRaw(uint256 netAssets, uint256 rate, uint256 scale) internal pure returns (uint256) {
        validateFee(rate, scale);
        return Math.mulDiv(netAssets, rate, scale, Math.Rounding.Ceil);
    }

    /// @notice Recover the fee included in gross redemption proceeds.
    /// @dev The fee fraction of gross proceeds is rate / (scale + rate). The sum must fit in uint256.
    /// @param grossAssets Raw asset units before deducting the fee.
    /// @param rate Fee charged on the net amount, e.g. 100 for 1% when scale is 10_000.
    /// @param scale Positive value representing 100%. The rate must not exceed this value.
    /// @return Fee to subtract in raw asset units, rounded up.
    function feeOnTotal(uint256 grossAssets, uint256 rate, uint256 scale) internal pure returns (uint256) {
        validateFee(rate, scale);
        return Math.mulDiv(grossAssets, rate, scale + rate, Math.Rounding.Ceil);
    }
}
