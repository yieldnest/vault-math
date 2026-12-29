// SPDX-License-Identifier: BSD-3-Clause
pragma solidity ^0.8.24;

import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";
import {FixedPointMathLib} from "solady/utils/FixedPointMathLib.sol";
import {Test} from "forge-std/Test.sol";
import {InterestMath} from "../src/InterestMath.sol";
import {RateMath} from "../src/RateMath.sol";

contract InterestRateMathTest is Test {
    function testLinearReturnAndInterest() public pure {
        assertEq(InterestMath.simpleInterest(1000e6, 1000, 182.5 days, 365 days, 1e4, Math.Rounding.Floor), 50e6);
        assertEq(RateMath.annualizedReturn(1000e6, 1050e6, 182.5 days, 365 days, 1e4), 1000);
        // Rounding the change to a scaled ratio before annualizing would lose this gain.
        assertEq(RateMath.annualizedReturn(1000, 1001, 1, 365, 100), 36);
        assertEq(InterestMath.simpleInterest(1, 1, 1, 365, 100, Math.Rounding.Floor), 0);
    }

    function testSimpleInterestBoundRounding() public pure {
        // 5% of 101 is 5.05 raw units. Round the final bound inward.
        uint256 down = InterestMath.simpleInterest(101, 5, 1, 1, 100, Math.Rounding.Floor);
        uint256 up = InterestMath.simpleInterest(101, 5, 1, 1, 100, Math.Rounding.Ceil);
        assertEq(101 + down, 106); // Maximum allowed growth
        assertEq(101 + up, 107); // Minimum required growth
        assertEq(101 - down, 96); // Maximum allowed loss
    }

    function testCompoundInterest() public pure {
        // sqrt(1.21) = 1.1 and 1.1 squared = 1.21. Allow for powWad approximation.
        assertApproxEqAbs(InterestMath.compoundInterest(1000e18, 2100, 1, 2, 1e4), 100e18, 10_000);
        assertApproxEqAbs(InterestMath.compoundInterest(1000e18, 1e17, 2, 1, 1e18), 210e18, 10_000);
        assertEq(
            InterestMath.compoundInterest(1000e18, 1, 2, 1, 10),
            InterestMath.compoundInterest(1000e18, 1e17, 2, 1, 1e18)
        );
        assertEq(InterestMath.compoundInterest(0, 1, 1, 1, 1), 0);
        assertEq(InterestMath.compoundInterest(1, 0, 1, 1, 1), 0);
        assertEq(InterestMath.compoundInterest(1, 1, 0, 1, 1), 0);
    }

    function testContinuousInterest() public pure {
        // Independent decimal reference for 1000 * (exp(0.1) - 1), scaled to 18 decimals.
        uint256 gain = InterestMath.continuousInterest(1000e18, 1000, 365 days, 365 days, 1e4);
        assertApproxEqAbs(gain, 105_170918075647624811, 10_000);
        assertEq(gain, InterestMath.continuousInterest(1000e18, 1e17, 1, 1, 1e18));
        assertEq(InterestMath.continuousInterest(1000e6, 1, 1, 1, 10), 105_170918);
        assertEq(InterestMath.continuousInterest(0, 1, 1, 1, 1), 0);
        assertEq(InterestMath.continuousInterest(1e18, 0, 1, 1, 1), 0);
        assertEq(InterestMath.continuousInterest(1e18, 1, 0, 1, 1), 0);
        assertEq(InterestMath.continuousInterest(1e18, 1, 1, 1, 1e19), 0);
    }

    function testContinuousRateChanges() public pure {
        // 5%, 8% and 12% for successive periods. Reference exponent = 5.7 / 365.
        uint256 rateTime = 500 * 10 days + 800 * 20 days + 1200 * 30 days;
        uint256 gain = InterestMath.continuousInterestFromAccumulator(1000e18, rateTime, 365 days, 1e4);
        assertApproxEqAbs(gain, 15_739012153805918338, 10_000);
        assertEq(InterestMath.continuousInterestFromAccumulator(1000e6, rateTime, 365 days, 1e4), 15_739012);
        assertEq(gain, InterestMath.continuousInterest(1000e18, 950, 60 days, 365 days, 1e4));
    }

    function testFuzzContinuousEquivalentAPY(uint96 principal, uint32 rate) public pure {
        // Compare exp(rate) with pow(1 + APY, 1) using the corresponding logarithmic rate.
        uint256 apy = uint256(rate % 10_001) * 1e14;
        uint256 continuousRate = uint256(FixedPointMathLib.lnWad(int256(1e18 + apy)));
        assertEq(
            InterestMath.continuousInterest(principal, continuousRate, 1, 1, 1e18),
            InterestMath.compoundInterest(principal, apy, 1, 1, 1e18)
        );
    }

    function testRelativeBounds() public pure {
        // The exact 5% band around 101 is [95.95, 106.05].
        assertEq(RateMath.lowerBound(101, 500, 1e4), 96);
        assertEq(RateMath.upperBound(101, 0.05e18, 1e18), 106);
        assertEq(RateMath.lowerBound(101, 100, 100), 0);
        assertEq(RateMath.upperBound(101, 200, 100), 303);
        assertEq(RateMath.lowerBound(101, 0, 100), 101);
        assertEq(RateMath.upperBound(101, 0, 100), 101);
        uint256 max = type(uint256).max;
        assertEq(RateMath.lowerBound(max, max - 1, max), 1);
        assertEq(RateMath.upperBound(max / 2, max, max), max - 1);
    }

    function testFuzzRelativeBounds(uint128 value, uint64 margin, uint64 denominator) public pure {
        uint256 d = uint256(denominator) + 1;
        uint256 lowerMargin = uint256(margin) % (d + 1);
        // Compare with the direct multipliers, rounding the lower bound up and the upper down.
        assertEq(RateMath.lowerBound(value, lowerMargin, d), (value * (d - lowerMargin) + d - 1) / d);
        assertEq(RateMath.upperBound(value, margin, d), value * (d + margin) / d);
    }

    function testChangeAndFlow() public pure {
        assertEq(RateMath.relativeChange(100, 95, 1e4), 500);
        assertEq(RateMath.relativeChange(100, 105, 1e4), 500);
        assertEq(RateMath.relativeChange(100, 100, 1e4), 0);
        assertEq(RateMath.ratePerSecond(100e6, 100, 1e6, 1e18), 1e18);
        assertEq(RateMath.ratePerSecond(1e6, 3, 1e6, 100), 33);
    }

    function testFuzzLinearMath(uint96 principal, uint64 rate, uint32 elapsed, uint32 year, uint64 scale) public pure {
        uint256 y = uint256(year) + 1;
        uint256 d = uint256(scale) + 1;
        uint256 p = uint256(principal) + 1;
        uint256 t = uint256(elapsed) + 1;
        assertEq(InterestMath.simpleInterest(p, rate, t, y, d, Math.Rounding.Floor), p * rate * t / y / d);
        uint256 numerator = p * rate * t;
        uint256 denominator = y * d;
        assertEq(
            InterestMath.simpleInterest(p, rate, t, y, d, Math.Rounding.Ceil),
            numerator / denominator + (numerator % denominator == 0 ? 0 : 1)
        );
        assertEq(RateMath.annualizedReturn(p, p + rate, t, y, d), uint256(rate) * y * d / p / t);
        assertEq(RateMath.relativeChange(p, p + rate, d), uint256(rate) * d / p);
        assertEq(RateMath.ratePerSecond(p, t, y, d), p * d / t / y);
    }

    function testInvalidInputs() public {
        vm.expectRevert(InterestMath.InvalidYear.selector);
        this.invalid(0);
        vm.expectRevert(InterestMath.InvalidScale.selector);
        this.invalid(1);
        vm.expectRevert(RateMath.InvalidInitialValue.selector);
        this.invalid(2);
        vm.expectRevert(RateMath.NegativeReturn.selector);
        this.invalid(3);
        vm.expectRevert(RateMath.InvalidDuration.selector);
        this.invalid(4);
        vm.expectRevert(RateMath.InvalidUnit.selector);
        this.invalid(5);
        vm.expectRevert(RateMath.InvalidScale.selector);
        this.invalid(6);
        vm.expectRevert(InterestMath.InvalidScale.selector);
        this.invalid(7);
        vm.expectRevert(InterestMath.InvalidYear.selector);
        this.invalid(8);
        vm.expectRevert(FixedPointMathLib.ExpOverflow.selector);
        this.invalid(9);
        vm.expectRevert(RateMath.InvalidScale.selector);
        this.invalid(10);
        vm.expectRevert(RateMath.InvalidScale.selector);
        this.invalid(11);
        vm.expectRevert(abi.encodeWithSelector(RateMath.InvalidLowerMargin.selector, 101, 100));
        this.invalid(12);
    }

    function invalid(uint256 scenario) external pure returns (uint256) {
        if (scenario == 0) return InterestMath.simpleInterest(1, 1, 1, 0, 1, Math.Rounding.Floor);
        if (scenario == 1) return InterestMath.compoundInterest(1, 1, 1, 1, 0);
        if (scenario == 2) return RateMath.relativeChange(0, 1, 1);
        if (scenario == 3) return RateMath.annualizedReturn(2, 1, 1, 1, 1);
        if (scenario == 4) return RateMath.annualizedReturn(1, 2, 0, 1, 1);
        if (scenario == 5) return RateMath.ratePerSecond(1, 1, 0, 1);
        if (scenario == 6) return RateMath.ratePerSecond(1, 1, 1, 0);
        if (scenario == 7) return InterestMath.continuousInterest(0, 0, 0, 1, 0);
        if (scenario == 8) return InterestMath.continuousInterestFromAccumulator(1, 1, 0, 1);
        if (scenario == 9) return InterestMath.continuousInterest(1, 136, 1, 1, 1);
        if (scenario == 10) return RateMath.lowerBound(1, 0, 0);
        if (scenario == 11) return RateMath.upperBound(1, 0, 0);
        return RateMath.lowerBound(1, 101, 100);
    }
}
