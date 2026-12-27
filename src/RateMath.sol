// SPDX-License-Identifier: BSD-3-Clause
pragma solidity ^0.8.24;

import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";

/// @notice Scaled changes, annual returns and token flows. All results round down.
library RateMath {
    error InvalidScale();
    error InvalidDuration();
    error InvalidInitialValue();
    error InvalidUnit();
    error NegativeReturn();

    /// @notice Magnitude of a gain or loss relative to the starting value.
    function relativeChange(uint256 initialValue, uint256 finalValue, uint256 scale) internal pure returns (uint256) {
        if (scale == 0) revert InvalidScale();
        if (initialValue == 0) revert InvalidInitialValue();
        uint256 delta = finalValue >= initialValue ? finalValue - initialValue : initialValue - finalValue;
        return Math.mulDiv(delta, scale, initialValue);
    }

    /// @notice Linear annualized gain. Use the same time unit for elapsed and year.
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

    /// @notice Whole tokens per second multiplied by rateScale.
    /// @param tokenUnit Raw units per whole token, e.g. 1e6 for USDC.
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
