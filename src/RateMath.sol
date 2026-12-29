// SPDX-License-Identifier: BSD-3-Clause
pragma solidity ^0.8.24;

import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";

/// @notice Relative bounds, scaled changes, annual returns and token flows.
library RateMath {
    error InvalidScale();
    error InvalidLowerMargin(uint256 margin, uint256 scale);
    error InvalidDuration();
    error InvalidInitialValue();
    error InvalidUnit();
    error NegativeReturn();

    /// @notice Smallest integer within the allowed decrease from a reference value.
    /// @dev Subtracting a floor-rounded decrease rounds the lower bound up.
    /// @param value Reference amount in raw units.
    /// @param margin Maximum decrease, from zero through scale inclusive.
    /// @param scale Positive value representing 100%, e.g. 10_000 for basis points.
    /// @return Inclusive lower bound in the same units as value.
    function lowerBound(uint256 value, uint256 margin, uint256 scale) internal pure returns (uint256) {
        if (scale == 0) revert InvalidScale();
        if (margin > scale) revert InvalidLowerMargin(margin, scale);
        return value - Math.mulDiv(value, margin, scale);
    }

    /// @notice Largest integer within the allowed increase from a reference value.
    /// @dev Adding a floor-rounded increase avoids computing scale + margin, which can overflow.
    /// @param value Reference amount in raw units.
    /// @param margin Maximum increase. May exceed scale if the resulting bound fits in uint256.
    /// @param scale Positive value representing 100%, e.g. 10_000 for basis points.
    /// @return Inclusive upper bound in the same units as value, rounded down.
    function upperBound(uint256 value, uint256 margin, uint256 scale) internal pure returns (uint256) {
        if (scale == 0) revert InvalidScale();
        return value + Math.mulDiv(value, margin, scale);
    }

    /// @notice Measure the magnitude of a gain or loss relative to the starting value.
    /// @param initialValue Positive starting value used as the denominator.
    /// @param finalValue Ending value in the same units as initialValue.
    /// @param scale Positive value representing a 100% change.
    /// @return Absolute change as a fraction of initialValue, multiplied by scale and rounded down.
    function relativeChange(uint256 initialValue, uint256 finalValue, uint256 scale) internal pure returns (uint256) {
        if (scale == 0) revert InvalidScale();
        if (initialValue == 0) revert InvalidInitialValue();
        uint256 delta = finalValue >= initialValue ? finalValue - initialValue : initialValue - finalValue;
        return Math.mulDiv(delta, scale, initialValue);
    }

    /// @notice Annualize a nonnegative gain using linear growth.
    /// @dev The products year times scale and initialValue times elapsed must each fit in uint256.
    /// @param initialValue Positive starting value.
    /// @param finalValue Ending value in the same units. A decline reverts with NegativeReturn.
    /// @param elapsed Positive duration over which the gain accrued.
    /// @param year Positive length of an accounting year in the same time units as elapsed.
    /// @param scale Positive value representing 100% APR.
    /// @return Linear APR multiplied by scale and rounded down after annualization.
    function annualizedReturn(uint256 initialValue, uint256 finalValue, uint256 elapsed, uint256 year, uint256 scale)
        internal
        pure
        returns (uint256)
    {
        if (scale == 0) revert InvalidScale();
        if (initialValue == 0) revert InvalidInitialValue();
        if (elapsed == 0 || year == 0) revert InvalidDuration();
        if (finalValue < initialValue) revert NegativeReturn();
        return Math.mulDiv(finalValue - initialValue, year * scale, initialValue * elapsed);
    }

    /// @notice Convert a total token amount into a constant flow per second.
    /// @dev The product of duration and tokenUnit must fit in uint256.
    /// @param amount Raw token units to distribute over the full duration.
    /// @param duration Positive stream length in seconds.
    /// @param tokenUnit Raw units per whole token, e.g. 1e6 for USDC. Must be positive.
    /// @param rateScale Positive value representing one whole token per second.
    /// @return Scaled flow rate rounded down. A sufficiently small stream can round to zero.
    function ratePerSecond(uint256 amount, uint256 duration, uint256 tokenUnit, uint256 rateScale)
        internal
        pure
        returns (uint256)
    {
        if (duration == 0) revert InvalidDuration();
        if (tokenUnit == 0) revert InvalidUnit();
        if (rateScale == 0) revert InvalidScale();
        return Math.mulDiv(amount, rateScale, duration * tokenUnit);
    }
}
