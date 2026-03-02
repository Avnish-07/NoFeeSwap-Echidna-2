// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "../contracts/helpers/CalldataWrapper.sol";
import {InvalidNumberOfShares} from "../contracts/utilities/Errors.sol";

contract EchidnaInvalidSharesTest is CalldataWrapper {

    
    // FUZZED VARIABLES

    // If we set shares to 0 or > int128 max, and then return selector != InvalidNumberOfShares.selector, the test will fail
    int256 public shares; 
    uint256 public hookLen;     
    uint256 public content;     
    uint256 public gap;         

    // FIXED CONSTANTS

    uint256 public poolId = 1;
    int256 public logPriceMin = 1 << 60;
    int256 public logPriceMax = (1 << 60) + 1;
    uint256 constant GAP = 100;
    uint256 constant HOOK_LEN = 1;
    uint256 constant CONTENT = 1;

    // Helper functions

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

         uint256 safeLen = hookLen % 4;      // max 3 words
        uint256 safeGap = gap % 128;        // max 127 bytes

        bytes memory hookBytes = encodeHookData(safeLen, content);

        // Start hook from randomized position
        uint256 startHook = 5 * 32 + safeGap;

        return abi.encodePacked(
            bytes4(keccak256("_readModifyPositionInput()")),
            poolId,
            logPriceMin,
            logPriceMax,
            shares,
            startHook,
            bytes(new bytes(GAP)),
            hookBytes
        );
    }

    // Echidna Property

    function echidna_invalid_shares_only() public returns (bool) {

        bytes memory data = buildCalldata();

        (bool success, bytes memory returndata) = address(this).call(data);

        // Check invalid shares 
        bool invalid = (shares == 0 || shares > type(int128).max || shares < -int128(type(int128).max));

        if (invalid) {

            // Must revert
            if (success) return false;

            // Check that the revert selector matches InvalidNumberOfShares
            if (returndata.length < 4) return false;
            bytes4 selector;
            assembly {
                selector := mload(add(returndata, 32))
            }

            selector= selector & 0xFFFFFFFF; // mask only first 4 

            return selector == InvalidNumberOfShares.selector;

        } else {

            // If shares are valid, the call should succeed
            return success;
        }
    }
}