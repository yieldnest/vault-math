// SPDX-License-Identifier: BSD-3-Clause
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {InterestMath} from "../src/InterestMath.sol";
import {RateMath} from "../src/RateMath.sol";

contract InterestRateMathTest is Test {
    function testLinearReturnAndInterest() public pure {
        assertEq(InterestMath.simpleInterest(1000e6, 1000, 182.5 days, 365 days, 1e4), 50e6);
        assertEq(RateMath.annualizedReturn(1000e6, 1050e6, 182.5 days, 365 days, 1e4), 1000);
        // Rounding the change to a scaled ratio before annualizing would lose this gain.
        assertEq(RateMath.annualizedReturn(1000, 1001, 1, 365, 100), 36);
        assertEq(InterestMath.simpleInterest(1, 1, 1, 365, 100), 0);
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
        assertEq(InterestMath.simpleInterest(p, rate, t, y, d), p * rate * t / y / d);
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
    }

    function invalid(uint256 scenario) external pure returns (uint256) {
        if (scenario == 0) return InterestMath.simpleInterest(1, 1, 1, 0, 1);
        if (scenario == 1) return InterestMath.compoundInterest(1, 1, 1, 1, 0);
        if (scenario == 2) return RateMath.relativeChange(0, 1, 1);
        if (scenario == 3) return RateMath.annualizedReturn(2, 1, 1, 1, 1);
        if (scenario == 4) return RateMath.annualizedReturn(1, 2, 0, 1, 1);
        if (scenario == 5) return RateMath.ratePerSecond(1, 1, 0, 1);
        return RateMath.ratePerSecond(1, 1, 1, 0);
    }
}
