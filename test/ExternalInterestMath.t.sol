// SPDX-License-Identifier: BSD-3-Clause
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {InterestMath} from "../src/InterestMath.sol";

// Foundry deploys and links this test library. The internal math compiles into its runtime code.
library ExternalInterestMath {
    function compoundInterest(uint256 principal, uint256 rate, uint256 elapsed, uint256 year, uint256 scale)
        external
        pure
        returns (uint256)
    {
        return InterestMath.compoundInterest(principal, rate, elapsed, year, scale);
    }
}

contract DirectConsumer {
    function compoundInterest(uint256 principal, uint256 rate, uint256 elapsed, uint256 year, uint256 scale)
        external
        pure
        returns (uint256)
    {
        return InterestMath.compoundInterest(principal, rate, elapsed, year, scale);
    }
}

contract LinkedConsumer {
    function compoundInterest(uint256 principal, uint256 rate, uint256 elapsed, uint256 year, uint256 scale)
        external
        pure
        returns (uint256)
    {
        return ExternalInterestMath.compoundInterest(principal, rate, elapsed, year, scale);
    }
}

contract ExternalInterestMathTest is Test {
    DirectConsumer private direct;
    LinkedConsumer private linked;

    function setUp() public {
        direct = new DirectConsumer();
        linked = new LinkedConsumer();
    }

    function testLinkedCall() public {
        uint256 expected = direct.compoundInterest(1000e18, 1000, 730 days, 365 days, 1e4);
        assertApproxEqAbs(expected, 210e18, 10_000);

        vm.expectCall(
            address(ExternalInterestMath),
            abi.encodeWithSelector(
                ExternalInterestMath.compoundInterest.selector, 1000e18, 1000, 730 days, 365 days, 1e4
            ),
            1
        );
        assertEq(linked.compoundInterest(1000e18, 1000, 730 days, 365 days, 1e4), expected);
    }

    function testRuntimeBytecode() public {
        uint256 directSize = address(direct).code.length;
        uint256 linkedSize = address(linked).code.length;
        uint256 librarySize = address(ExternalInterestMath).code.length;
        emit log_named_uint("Direct consumer bytes", directSize);
        emit log_named_uint("Linked consumer bytes", linkedSize);
        emit log_named_uint("Shared library bytes", librarySize);
        assertGt(librarySize, 0);
        assertGt(linkedSize, 0);
        assertLt(linkedSize, directSize);
    }

    function testLinkedRevert() public {
        vm.expectRevert(InterestMath.InvalidYear.selector);
        direct.compoundInterest(1000, 1, 1, 0, 100);
        vm.expectRevert(InterestMath.InvalidYear.selector);
        linked.compoundInterest(1000, 1, 1, 0, 100);
    }

    function testFuzzLinkedMatchesDirect(uint128 principal, uint32 rate, uint32 elapsed) public view {
        // Keep growth within powWad's range for up to 100% APY over ten years.
        uint256 bps = rate % 10_001;
        uint256 secondsElapsed = elapsed % (3650 days + 1);
        assertEq(
            linked.compoundInterest(principal, bps, secondsElapsed, 365 days, 1e4),
            direct.compoundInterest(principal, bps, secondsElapsed, 365 days, 1e4)
        );
    }
}
