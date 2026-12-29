// SPDX-License-Identifier: BSD-3-Clause
pragma solidity ^0.8.24;

import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";

/// @notice Share conversions with caller-supplied virtual balances.
/// @dev Pass virtualAssets in raw base units and virtualShares in raw share units.
///      Use the same offsets in both directions. YieldNest uses (1, 1).
library ShareMath {
    /// @notice Convert base units to shares using the adjusted vault totals.
    /// @dev The sum of totalBaseAssets and virtualAssets must be positive.
    /// @param baseAssets Raw base units to convert. Include the fee for an exact withdrawal.
    /// @param totalBaseAssets Accounted assets in raw base units, excluding virtual assets.
    /// @param totalSupply Outstanding raw shares, excluding virtual shares.
    /// @param virtualAssets Offset added to the asset total in raw base units.
    /// @param virtualShares Offset added to the supply in raw share units.
    /// @param rounding Use Floor for deposits or Ceil for exact withdrawals.
    /// @return Raw shares to mint or burn.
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

    /// @notice Convert shares to base units using the adjusted vault totals.
    /// @dev The sum of totalSupply and virtualShares must be positive.
    /// @param shares Raw shares to convert.
    /// @param totalBaseAssets Accounted assets in raw base units, excluding virtual assets.
    /// @param totalSupply Outstanding raw shares, excluding virtual shares.
    /// @param virtualAssets Offset added to the asset total in raw base units.
    /// @param virtualShares Offset added to the supply in raw share units.
    /// @param rounding Use Floor for redemptions or Ceil for exact share mints.
    /// @return Raw base units represented by the shares before fees.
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

    /// @notice Quote one whole share in base units at the current vault totals.
    /// @param totalBaseAssets Accounted assets in raw base units, excluding virtual assets.
    /// @param totalSupply Outstanding raw shares, excluding virtual shares.
    /// @param shareUnit Raw shares per whole share, e.g. 1e18 for an 18-decimal share.
    /// @param virtualAssets Offset added to the asset total in raw base units.
    /// @param virtualShares Offset added to the supply in raw share units.
    /// @return Raw base units per whole share, rounded down.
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
