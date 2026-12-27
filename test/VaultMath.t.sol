// SPDX-License-Identifier: BSD-3-Clause
pragma solidity ^0.8.24;

import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";

import {Test} from "forge-std/Test.sol";
import {ConversionMath} from "../src/ConversionMath.sol";
import {AssetMath} from "../src/AssetMath.sol";
import {ShareMath} from "../src/ShareMath.sol";
import {FeeMath} from "../src/FeeMath.sol";
import {DilutionMath} from "../src/DilutionMath.sol";

contract VaultMathTest is Test {
    Math.Rounding constant DOWN = Math.Rounding.Floor;
    Math.Rounding constant UP = Math.Rounding.Ceil;

    function testEmptyAndResidualAssets() public pure {
        assertEq(ShareMath.toShares(100, 0, 0, DOWN), 100);
        assertEq(ShareMath.toShares(100, 100, 0, DOWN), 0);
        assertEq(ShareMath.toAssets(1, 0, 99, DOWN), 0);
        assertEq(ShareMath.pricePerShare(199, 99, 100), 200);
    }

    function testMixedDecimalDepositAndRedeem() public pure {
        uint256 base = AssetMath.toBase(100e6, 1e18, 6, DOWN);
        assertEq(base, 100e18);
        uint256 shares = ShareMath.toShares(base, 1200e18, 1000e18, DOWN);
        assertEq(shares, 83_333333333333333333);
        uint256 redeemed = ShareMath.toAssets(shares, 1200e18, 1000e18, DOWN);
        assertEq(AssetMath.fromBase(redeemed, 1e18, 6, DOWN), 100e6 - 1);
    }

    function testConversionRoundsAtBothSteps() public pure {
        // 1.5 base units at two shares per unit. A fused calculation would give 3.
        assertEq(ShareMath.toShares(AssetMath.toBase(1, 15, 1, DOWN), 1, 3, DOWN), 2);
        assertEq(ShareMath.toShares(AssetMath.toBase(1, 15, 1, UP), 1, 3, UP), 4);
    }

    function testScaleDecimals() public pure {
        assertEq(AssetMath.scaleDecimals(1e6, 6, 18, UP), 1e18);
        assertEq(AssetMath.scaleDecimals(1e18 + 1, 18, 6, DOWN), 1e6);
        assertEq(AssetMath.scaleDecimals(1e18 + 1, 18, 6, UP), 1e6 + 1);
        assertEq(AssetMath.scaleDecimals(1, 77, 77, DOWN), 1);
        assertEq(AssetMath.scaleDecimals(1, 0, 77, DOWN), 1e77);
    }

    function testFullPrecision() public pure {
        uint256 max = type(uint256).max;
        assertEq(ShareMath.toAssets(max, max - 1, max - 1, DOWN), max);
        assertEq(AssetMath.toBase(max, 1e18, 18, UP), max);
        assertEq(AssetMath.toBase(1, 0, 18, DOWN), 0);
    }

    function testFees() public pure {
        assertEq(FeeMath.feeOnRaw(100, 1e6), 1);
        assertEq(FeeMath.feeOnTotal(101, 1e6), 1);
        assertEq(FeeMath.feeOnTotal(1, 1), 1);
        assertEq(FeeMath.feeOnTotal(100, 1e8), 50);
        assertEq(DilutionMath.performanceFeeShares(100, 0.1e18, 1100, 1000), 9);
        assertEq(DilutionMath.performanceFeeShares(1, 0.1e18, 1100, 1000), 0);
        assertEq(DilutionMath.sharesToMint(0, 0, 0), 0);
    }

    // Independent reference with bounded intermediates for both directions and rounding modes.
    function testFuzzConversions(uint64 amount, uint64 assets, uint64 supply, uint64 price, uint8 decimals, bool up)
        public
        pure
    {
        ConversionMath.Params memory p = ConversionMath.Params(assets, supply, uint256(price) + 1, decimals % 19);
        _checkConversions(amount, p, up);
    }

    function _checkConversions(uint256 amount, ConversionMath.Params memory p, bool up) private pure {
        uint256 unit = 10 ** uint256(p.assetDecimals);
        Math.Rounding rounding = up ? UP : DOWN;
        uint256 a = p.totalBaseAssets + 1;
        uint256 s = p.totalSupply + 1;
        (uint256 output, uint256 base) = ConversionMath.convertToShares(amount, p, rounding);
        assertEq(base, _div(amount * p.rate, unit, up));
        assertEq(output, _div(base * s, a, up));
        (output, base) = ConversionMath.convertToAssets(amount, p, rounding);
        assertEq(base, _div(amount * a, s, up));
        assertEq(output, _div(base * unit, p.rate, up));
    }

    function testConvertToAssetsRoundsAtBothSteps() public pure {
        ConversionMath.Params memory p = ConversionMath.Params(1, 3, 15, 1);
        (uint256 assets, uint256 base) = ConversionMath.convertToAssets(9, p, DOWN);
        assertEq(base, 4);
        assertEq(assets, 2);
        (assets, base) = ConversionMath.convertToAssets(9, p, UP);
        assertEq(base, 5);
        assertEq(assets, 4);
    }

    function _div(uint256 n, uint256 d, bool up) private pure returns (uint256) {
        return n / d + (up && n % d != 0 ? 1 : 0);
    }

    function testFuzzWithdrawalFeeRoundTrip(uint128 net, uint32 rate) public pure {
        rate %= 100_000_001;
        uint256 fee = FeeMath.feeOnRaw(net, rate);
        assertEq(fee, _div(uint256(net) * rate, 1e8, true));
        assertEq(FeeMath.feeOnTotal(net + fee, rate), fee);
    }

    function testFuzzPerformanceFee(uint96 gain, uint96 principal, uint96 supply, uint64 rate) public pure {
        rate %= 1e18 + 1;
        uint256 total = uint256(principal) + 1 + gain;
        uint256 fee = uint256(gain) * rate / 1e18;
        assertEq(DilutionMath.performanceFeeShares(gain, rate, total, supply), fee * supply / (total - fee));
    }

    function testInvalidInputs() public {
        vm.expectRevert(AssetMath.ZeroRate.selector);
        this.invalid(0);
        vm.expectRevert(abi.encodeWithSelector(AssetMath.ExponentTooLarge.selector, uint8(78)));
        this.invalid(1);
        vm.expectRevert(abi.encodeWithSelector(FeeMath.InvalidWithdrawalFee.selector, 1e8 + 1));
        this.invalid(2);
        vm.expectRevert(DilutionMath.FeesExceedOrEqualAssets.selector);
        this.invalid(3);
        vm.expectRevert(abi.encodeWithSelector(DilutionMath.InvalidPerformanceFee.selector, 1e18 + 1));
        this.invalid(4);
    }

    function invalid(uint256 scenario) external pure returns (uint256) {
        if (scenario == 0) return AssetMath.fromBase(1, 0, 6, DOWN);
        if (scenario == 1) return AssetMath.toBase(1, 1, 78, DOWN);
        if (scenario == 2) return FeeMath.feeOnRaw(1, 1e8 + 1);
        if (scenario == 3) return DilutionMath.sharesToMint(1, 1, 1);
        return DilutionMath.performanceFeeShares(1, 1e18 + 1, 2, 1);
    }
}
