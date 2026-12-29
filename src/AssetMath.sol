// SPDX-License-Identifier: BSD-3-Clause
pragma solidity ^0.8.24;

import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";

/// @notice Rates are raw base units per one whole asset. Amounts are raw token units.
library AssetMath {
    error ZeroRate();
    error ExponentTooLarge(uint8 exponent);

    /// @notice Quote an asset amount in base units at the supplied rate.
    /// @param assets Raw asset units to convert.
    /// @param rate Raw base units per whole asset. A zero rate gives a zero quote.
    /// @param assetDecimals Decimal places of the input asset, at most 77.
    /// @param rounding Use Floor for deposit credit or Ceil for an exact withdrawal.
    /// @return Equivalent amount in raw base units.
    function toBase(uint256 assets, uint256 rate, uint8 assetDecimals, Math.Rounding rounding)
        internal
        pure
        returns (uint256)
    {
        return Math.mulDiv(assets, rate, _unit(assetDecimals), rounding);
    }

    /// @notice Quote a base amount in units of the requested asset.
    /// @param baseAssets Raw base units to convert.
    /// @param rate Raw base units per whole asset. A zero rate reverts with ZeroRate.
    /// @param assetDecimals Decimal places of the output asset, at most 77.
    /// @param rounding Use Floor for redemption proceeds or Ceil for the cost of an exact mint.
    /// @return Equivalent amount in raw asset units.
    function fromBase(uint256 baseAssets, uint256 rate, uint8 assetDecimals, Math.Rounding rounding)
        internal
        pure
        returns (uint256)
    {
        if (rate == 0) revert ZeroRate();
        return Math.mulDiv(baseAssets, _unit(assetDecimals), rate, rounding);
    }

    /// @notice Change the decimal precision of a quantity without applying an exchange rate.
    /// @dev The decimal difference must be at most 77. Scaling up reverts if the result exceeds uint256.
    /// @param amount Raw amount at the source precision.
    /// @param fromDecimals Decimal places in the source representation.
    /// @param toDecimals Decimal places in the target representation.
    /// @param rounding Direction for discarded digits when scaling down. Scaling up is exact.
    /// @return Raw amount at the target precision.
    function scaleDecimals(uint256 amount, uint8 fromDecimals, uint8 toDecimals, Math.Rounding rounding)
        internal
        pure
        returns (uint256)
    {
        if (fromDecimals == toDecimals) return amount;
        if (fromDecimals < toDecimals) return amount * _unit(toDecimals - fromDecimals);
        return Math.mulDiv(amount, 1, _unit(fromDecimals - toDecimals), rounding);
    }

    /// @notice Calculate the number of raw units in one whole unit.
    /// @param exponent Decimal places, at most 77 so the power of ten fits in uint256.
    /// @return Ten raised to the supplied exponent.
    function _unit(uint8 exponent) private pure returns (uint256) {
        if (exponent > 77) revert ExponentTooLarge(exponent);
        return 10 ** uint256(exponent);
    }
}
