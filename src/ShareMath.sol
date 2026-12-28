// SPDX-License-Identifier: BSD-3-Clause
pragma solidity ^0.8.24;

import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";

/// @notice Share conversions with caller-supplied virtual balances.
/// @dev Pass virtualAssets in raw base units and virtualShares in raw share units.
///      Use the same offsets in both directions. YieldNest uses (1, 1).
library ShareMath {
    /// @dev Floor for deposits, ceil for exact-asset withdrawals including fees.
    function toShares(
        uint256 baseAssets,
        uint256 totalBaseAssets,
        uint256 totalSupply,
        uint256 virtualAssets,
        uint256 virtualShares,
        Math.Rounding rounding
    ) internal pure returns (uint256) {
        return Math.mulDiv(baseAssets, totalSupply + virtualShares, totalBaseAssets + virtualAssets, rounding);
    }

    /// @dev Floor for redemptions, ceil for exact-share mints.
    function toAssets(
        uint256 shares,
        uint256 totalBaseAssets,
        uint256 totalSupply,
        uint256 virtualAssets,
        uint256 virtualShares,
        Math.Rounding rounding
    ) internal pure returns (uint256) {
        return Math.mulDiv(shares, totalBaseAssets + virtualAssets, totalSupply + virtualShares, rounding);
    }

    /// @notice Base units quoted for one whole share using the vault's conversion rules.
    /// @param shareUnit Raw shares per whole share, e.g. 1e18.
    function pricePerShare(
        uint256 totalBaseAssets,
        uint256 totalSupply,
        uint256 shareUnit,
        uint256 virtualAssets,
        uint256 virtualShares
    ) internal pure returns (uint256) {
        return toAssets(shareUnit, totalBaseAssets, totalSupply, virtualAssets, virtualShares, Math.Rounding.Floor);
    }
}
