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

    /// @notice Calculate the magnitude of a linear change at the supplied APR.
    /// @param principal Starting value in raw units, held constant throughout the period.
    /// @param rate Absolute APR in units of scale, e.g. 500 for a 5% gain or loss when scale is 10_000.
    /// @param elapsed Duration at this rate, in the same time units as year.
    /// @param year Positive length of one accounting year, e.g. 365 days if elapsed is in seconds.
    /// @param scale Positive value representing 100% APR.
    /// @param rounding Use Floor for a maximum allowed gain so the projected upper bound stays
    ///      at or below the exact cap. Use Ceil for a minimum required gain so the lower bound
    ///      stays at or above the exact minimum. When subtracting a loss, Floor on the loss
    ///      rounds the remaining value up. The caller handles the sign and any clamp at zero.
    /// @return Unsigned change in the same raw units as principal, rounded once at the final division.
    function simpleInterest(
        uint256 principal,
        uint256 rate,
        uint256 elapsed,
        uint256 year,
        uint256 scale,
        Math.Rounding rounding
    ) internal pure returns (uint256) {
        if (scale == 0) revert InvalidScale();
        if (year == 0) revert InvalidYear();
        if (principal == 0 || rate == 0 || elapsed == 0) return 0;
        return Math.mulDiv(principal, rate * elapsed, scale * year, rounding);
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

        return _interestFromGrowth(principal, growth);
    }

    /// @notice Interest earned at a fixed continuously compounded annual rate.
    /// @dev A rate of 10% gives about 10.517% growth over one year.
    ///      Interest = principal * (exp(rate * elapsed / (rateScale * year)) - 1).
    /// @param principal Starting balance in raw token units.
    /// @param rate Continuous annual rate, e.g. 1000 for 10% with rateScale = 10_000.
    /// @param elapsed Time at this rate, in the same units as year.
    /// @param year Positive length of an accounting year.
    /// @param rateScale Positive value representing a rate of 100%.
    /// @return Estimated interest in raw token units, excluding principal.
    function continuousInterest(uint256 principal, uint256 rate, uint256 elapsed, uint256 year, uint256 rateScale)
        internal
        pure
        returns (uint256)
    {
        uint256 rateTime = principal == 0 ? 0 : rate * elapsed;
        return continuousInterestFromAccumulator(principal, rateTime, year, rateScale);
    }

    /// @notice Interest earned across rate changes on a constant principal, excluding the principal itself.
    /// @dev Add rate * elapsed for each interval using the same scale and year. For a cumulative index,
    ///      pass the difference since the principal was last settled. Settle before changing principal.
    ///      The accumulated sum and rateScale * year must fit uint256. Extreme exponents can revert.
    /// @param principal Starting balance in raw token units, constant across all intervals.
    /// @param accumulatedRateTime Sum of scaled continuous annual rates times their respective durations.
    /// @param year Positive length of one accounting year in the time units used for each duration.
    /// @param rateScale Positive value representing a 100% continuous annual rate across all intervals.
    /// @return Estimated interest across all intervals in raw token units, excluding principal.
    function continuousInterestFromAccumulator(
        uint256 principal,
        uint256 accumulatedRateTime,
        uint256 year,
        uint256 rateScale
    ) internal pure returns (uint256) {
        if (rateScale == 0) revert InvalidScale();
        if (year == 0) revert InvalidYear();
        if (principal == 0 || accumulatedRateTime == 0) return 0;

        // Floor the combined exponent once to 18 decimals, then evaluate exp once for the whole period.
        uint256 exponent = Math.mulDiv(accumulatedRateTime, FixedPointMathLib.WAD, rateScale * year);
        return _interestFromGrowth(principal, FixedPointMathLib.expWad(SafeCast.toInt256(exponent)));
    }

    /// @notice Convert a growth multiplier into interest earned on the starting balance.
    /// @param principal Starting balance in raw token units.
    /// @param growth Fixed-point multiplier including principal, where one WAD represents no change.
    /// @return Gain rounded down to raw token units, or zero for a multiplier at or below one WAD.
    function _interestFromGrowth(uint256 principal, int256 growth) private pure returns (uint256) {
        // A multiplier at or below 1.0 leaves no positive interest to pay.
        if (growth <= SafeCast.toInt256(FixedPointMathLib.WAD)) return 0;

        // Remove the principal's 1.0 from the multiplier, then round down to whole raw token units.
        return Math.mulDiv(principal, SafeCast.toUint256(growth) - FixedPointMathLib.WAD, FixedPointMathLib.WAD);
    }
}
