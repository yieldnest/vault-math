// SPDX-License-Identifier: BSD-3-Clause
pragma solidity ^0.8.24;

import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";

/// @notice Rates are raw base units per one whole asset. Amounts are raw token units.
library AssetMath {
    error ZeroRate();
    error ExponentTooLarge(uint8 exponent);

    function toBase(uint256 assets, uint256 rate, uint8 assetDecimals, Math.Rounding rounding)
        internal
        pure
        returns (uint256)
    {
        return Math.mulDiv(assets, rate, _unit(assetDecimals), rounding);
    }

    function fromBase(uint256 baseAssets, uint256 rate, uint8 assetDecimals, Math.Rounding rounding)
        internal
        pure
        returns (uint256)
    {
        if (rate == 0) revert ZeroRate();
        return Math.mulDiv(baseAssets, _unit(assetDecimals), rate, rounding);
    }

    /// @notice Rescale the same quantity without applying an exchange rate.
    function scaleDecimals(uint256 amount, uint8 fromDecimals, uint8 toDecimals, Math.Rounding rounding)
        internal
        pure
        returns (uint256)
    {
        if (fromDecimals == toDecimals) return amount;
        if (fromDecimals < toDecimals) return amount * _unit(toDecimals - fromDecimals);
        return Math.mulDiv(amount, 1, _unit(fromDecimals - toDecimals), rounding);
    }

    function _unit(uint8 exponent) private pure returns (uint256) {
        if (exponent > 77) revert ExponentTooLarge(exponent);
        return 10 ** uint256(exponent);
    }
}
