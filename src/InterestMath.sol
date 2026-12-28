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

    /// @notice Estimate the interest earned over all or part of a year at a fixed effective APY.
    /// @dev The exponent is the fraction of an accounting year that has elapsed.
    ///      interest = principal * ((1 + rate / scale) ** (elapsed / year) - 1).
    ///      The full principal must earn the same APY throughout the period. Settle interest
    ///      before a deposit, withdrawal, external reward, loss or rate change, then start a new period.
    ///      The caller enforces any APY cap. Extreme inputs can exceed powWad's range and revert.
    /// @param principal Eligible starting balance in raw token units.
    /// @param rate Effective annual yield in units of scale, e.g. 1000 for 10% when scale is 10_000.
    /// @param elapsed Time since the start of the period, in the same units as year.
    /// @param year Length of one accounting year, e.g. 365 days if elapsed is in seconds. Must be positive.
    /// @param scale Positive value representing 100% APY.
    /// @return Interest alone in raw token units. The power approximation can err in either direction.
    function compoundInterest(uint256 principal, uint256 rate, uint256 elapsed, uint256 year, uint256 scale)
        internal
        pure
        returns (uint256)
    {
        if (scale == 0) revert InvalidScale();
        if (year == 0) revert InvalidYear();
        if (principal == 0 || rate == 0 || elapsed == 0) return 0;

        // Solady's powWad uses 1e18 for 1.0 in both inputs and its result, independent of the caller's rate scale.
        // Both conversions round down, so tiny inputs can become zero.
        uint256 rateWad = Math.mulDiv(rate, FixedPointMathLib.WAD, scale);
        uint256 exponent = Math.mulDiv(elapsed, FixedPointMathLib.WAD, year);

        // Raise the annual multiplier to the elapsed fraction of a year.
        // For example, half a year at 21% APY gives sqrt(1.21) = 1.10, or about 1.10e18 in WAD.
        int256 growth =
            FixedPointMathLib.powWad(SafeCast.toInt256(FixedPointMathLib.WAD + rateWad), SafeCast.toInt256(exponent));

        // A multiplier at or below 1.0 leaves no positive interest to pay.
        if (growth <= SafeCast.toInt256(FixedPointMathLib.WAD)) return 0;

        // Remove the principal's 1.0 from the multiplier, then round down to whole raw token units.
        return Math.mulDiv(principal, SafeCast.toUint256(growth) - FixedPointMathLib.WAD, FixedPointMathLib.WAD);
    }
}
