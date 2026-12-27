// SPDX-License-Identifier: BSD-3-Clause
pragma solidity ^0.8.24;

import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";
import {SafeCast} from "@openzeppelin/contracts/utils/math/SafeCast.sol";
import {FixedPointMathLib} from "solady/utils/FixedPointMathLib.sol";

/// @notice Interest earned on a constant principal, excluding the principal itself.
/// @dev Rate / scale is the annual rate. Use the same time unit for elapsed and year.
library InterestMath {
    error InvalidScale();
    error InvalidYear();

    /// @notice Linear interest at the supplied APR, rounded down.
    function simpleInterest(uint256 principal, uint256 rate, uint256 elapsed, uint256 year, uint256 scale)
        internal
        pure
        returns (uint256)
    {
        if (scale == 0) revert InvalidScale();
        if (year == 0) revert InvalidYear();
        if (principal == 0 || rate == 0 || elapsed == 0) return 0;
        return Math.mulDiv(principal, rate * elapsed, scale * year);
    }

    /// @notice Approximate interest at the supplied effective APY using Solady's 18-decimal power.
    function compoundInterest(uint256 principal, uint256 rate, uint256 elapsed, uint256 year, uint256 scale)
        internal
        pure
        returns (uint256)
    {
        if (scale == 0) revert InvalidScale();
        if (year == 0) revert InvalidYear();
        if (principal == 0 || rate == 0 || elapsed == 0) return 0;

        uint256 rateWad = Math.mulDiv(rate, 1e18, scale);
        uint256 exponent = Math.mulDiv(elapsed, 1e18, year);
        int256 growth = FixedPointMathLib.powWad(SafeCast.toInt256(1e18 + rateWad), SafeCast.toInt256(exponent));
        if (growth <= 1e18) return 0;
        return Math.mulDiv(principal, SafeCast.toUint256(growth) - 1e18, 1e18);
    }
}
