// SPDX-License-Identifier: BSD-3-Clause
pragma solidity ^0.8.24;

import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";
import {AssetMath} from "./AssetMath.sol";
import {ShareMath} from "./ShareMath.sol";

/// @notice Convert between assets and shares through base units using a single snapshot.
library ConversionMath {
    struct Params {
        uint256 totalBaseAssets;
        uint256 totalSupply;
        uint256 rate; // Raw base units per whole asset
        uint8 assetDecimals;
        uint256 virtualAssets; // Raw base units
        uint256 virtualShares; // Raw share units
    }

    /// @notice Convert shares to gross assets, rounding each step independently.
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

    /// @notice Convert assets to shares, rounding each step independently.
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
