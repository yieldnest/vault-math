// SPDX-License-Identifier: BSD-3-Clause
pragma solidity ^0.8.24;

import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";
import {AssetMath} from "./AssetMath.sol";
import {ShareMath} from "./ShareMath.sol";

/// @notice Convert between assets and shares through base units using a single snapshot.
library ConversionMath {
    /// @notice Supply the virtual balances separately from the vault totals.
    struct Params {
        uint256 totalBaseAssets;
        uint256 totalSupply;
        uint256 rate; // Raw base units per whole asset
        uint8 assetDecimals;
        uint256 virtualAssets; // Raw base units
        uint256 virtualShares; // Raw share units
    }

    /// @notice Convert shares to gross assets through an intermediate base amount.
    /// @param shares Raw shares to convert.
    /// @param p Vault totals, virtual balances and asset pricing from one snapshot. The rate must be positive.
    /// @param rounding Applied at both steps. Use Floor for redemptions or Ceil for exact share mints.
    /// @return assets Gross proceeds or mint cost in raw asset units.
    /// @return baseAssets Rounded raw base units used to calculate assets.
    function convertToAssets(uint256 shares, Params memory p, Math.Rounding rounding)
        internal
        pure
        returns (uint256 assets, uint256 baseAssets)
    {
        baseAssets = ShareMath.toAssets(
            shares, p.totalBaseAssets, p.totalSupply, p.virtualAssets, p.virtualShares, rounding
        );
        assets = AssetMath.fromBase(baseAssets, p.rate, p.assetDecimals, rounding);
    }

    /// @notice Convert assets to shares through an intermediate base amount.
    /// @param assets Raw asset units to convert. Include the fee for an exact withdrawal.
    /// @param p Vault totals, virtual balances and asset pricing from one snapshot.
    /// @param rounding Applied at both steps. Use Floor for deposits or Ceil for exact withdrawals.
    /// @return shares Raw shares to mint or burn.
    /// @return baseAssets Rounded raw base units used to calculate shares.
    function convertToShares(uint256 assets, Params memory p, Math.Rounding rounding)
        internal
        pure
        returns (uint256 shares, uint256 baseAssets)
    {
        baseAssets = AssetMath.toBase(assets, p.rate, p.assetDecimals, rounding);
        shares = ShareMath.toShares(
            baseAssets, p.totalBaseAssets, p.totalSupply, p.virtualAssets, p.virtualShares, rounding
        );
    }
}
