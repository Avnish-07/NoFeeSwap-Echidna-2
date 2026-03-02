// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "../contracts/helpers/CalldataWrapper.sol";
import {LogPriceOutOfRange} from "../contracts/utilities/Errors.sol";
import {X59, zeroX59, sixteenX59, thirtyTwoX59} from "../contracts/utilities/X59.sol";

contract EchidnaInvalidLogPriceTest is CalldataWrapper {

    
    // FUZZED VARIABLES

    uint256 public poolId;

    // Fuzzing logPriceMin and logPriceMax directly is correct.
    // The function readModifyPositionInput internally computes qMin/qMax
    // and will revert if these derived values are out of allowed range.

    // set logPriceMin and logPriceMax to type(int256).min and return selector != LogPriceOutOfRange.selector will cause the test to fail
    int256 public logPriceMin;
    int256 public logPriceMax;

    // FIXED CONSTANTS

    uint256 constant GAP = 100;
    int256 constant SHARES = 1;
    uint256 constant HOOK_LEN = 1;
    uint256 constant CONTENT = 1;

    // Helper: Encode Hook Data

    function encodeHookData(uint256 len, uint256 val)
        internal
        pure
        returns (bytes memory)
    {
        bytes memory data = new bytes(len * 32);
        for (uint256 i = 0; i < len; i++) {
            assembly {
                mstore(add(add(data, 32), mul(i, 32)), val)
            }
        }
        return data;
    }

    // Build Raw Calldata

    function buildCalldata() internal view returns (bytes memory) {

        bytes memory hookBytes = encodeHookData(HOOK_LEN, CONTENT);

        uint256 startHook = 5 * 32 + GAP;

        return abi.encodePacked(
            bytes4(keccak256("_readModifyPositionInput()")),
            poolId,
            logPriceMin,
            logPriceMax,
            SHARES,
            startHook,
            bytes(new bytes(GAP)),
            hookBytes
        );
    }

    // Echidna Property

    function echidna_invalid_log_prices_only() public returns (bool) {

        bytes memory data = buildCalldata();

        (bool success, bytes memory returndata) = address(this).call(data);

        
        // Recompute shift 

        int256 qOffset = int256((poolId >> 180) & 0xFF);
        if (qOffset >= 128) {
            qOffset -= 256;
        }

        X59 shift = getLogOffsetFromPoolId(poolId) - sixteenX59;

        X59 qMin = X59.wrap(logPriceMin) - shift;
        X59 qMax = X59.wrap(logPriceMax) - shift;

        bool invalid = (qMin <= zeroX59 || qMin >= thirtyTwoX59) ||
               (qMax <= zeroX59 || qMax >= thirtyTwoX59);

        if (invalid) {

            // Must revert
            if (success) return false;

            if (returndata.length < 4) return false;

            bytes4 selector;
            assembly {
                selector := mload(add(returndata, 32))
            }

            selector= selector & 0xFFFFFFFF; // mask only first 4 bytes

            return selector == LogPriceOutOfRange.selector;

        } else {

            // Must succeed for valid log price ranges
            return success;
        }
    }
}