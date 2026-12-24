// SPDX-License-Identifier: BSD-3-Clause
pragma solidity ^0.8.24;

import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";

/// @notice YieldNest share conversions in raw base units, with one virtual unit on each side.
library ShareMath {
    /// @dev Floor for deposits, ceil for exact-asset withdrawals including fees.
    function toShares(uint256 baseAssets, uint256 totalBaseAssets, uint256 totalSupply, Math.Rounding rounding)
        internal
        pure
        returns (uint256)
    {
        return Math.mulDiv(baseAssets, totalSupply + 1, totalBaseAssets + 1, rounding);
    }

    /// @dev Floor for redemptions, ceil for exact-share mints.
    function toAssets(uint256 shares, uint256 totalBaseAssets, uint256 totalSupply, Math.Rounding rounding)
        internal
        pure
        returns (uint256)
    {
        return Math.mulDiv(shares, totalBaseAssets + 1, totalSupply + 1, rounding);
    }

    /// @notice Base units quoted for one whole share using the vault's conversion rules.
    /// @param shareUnit Raw shares per whole share, e.g. 1e18.
    function pricePerShare(uint256 totalBaseAssets, uint256 totalSupply, uint256 shareUnit)
        internal
        pure
        returns (uint256)
    {
        return toAssets(shareUnit, totalBaseAssets, totalSupply, Math.Rounding.Floor);
    }
}
