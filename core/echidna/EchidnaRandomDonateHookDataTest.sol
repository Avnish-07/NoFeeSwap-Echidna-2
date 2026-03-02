// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "../contracts/helpers/CalldataWrapper.sol";
import {HookDataTooLong} from "../contracts/utilities/Errors.sol";

contract EchidnaRandomDonateHookDataTest is CalldataWrapper {

    // FUZZED VARIABLES

    // If we set hookDataByteCount=65536 and then set  return selector != HookDataTooLong.selector, the test will fail.
    uint256 public hookDataByteCount; // interpreted as bytes
    uint256 public content;


    // FIXED CONSTANTS
    uint256 constant POOL_ID = 123;
    int256 constant SHARES = 1;

    
    // Helper function to generate hook data
    function generateHookBytes(uint256 byteLen, uint256 seed)
        internal
        pure
        returns (bytes memory)
    {
        bytes memory data = new bytes(byteLen);

        for (uint256 i = 0; i < byteLen; i += 32) {
            bytes32 value = keccak256(abi.encode(seed, i));
            assembly {
                mstore(add(add(data, 32), i), value)
            }
        }

        return data;
    }

    
    // Echidna Property
    function echidna_hook_data_too_long_only() public returns (bool) {

        // Bound size to avoid OOG but allow > uint16
        uint256 actualByteLen = hookDataByteCount % 70000; // 70k so bytes range will be 0-69999

        bytes memory hookBytes = generateHookBytes(actualByteLen, content);

        // Build calldata for _readDonateInput()
        bytes memory data = abi.encodeWithSelector(
            this._readDonateInput.selector,
            POOL_ID,
            SHARES,
            hookBytes
        );

        (bool success, bytes memory returndata) = address(this).call(data);

        bool tooLong = actualByteLen > type(uint16).max;

        if (tooLong) {

            // MUST revert
            if (success) return false;

            // Must return correct error selector
            if (returndata.length < 4) return false;

            bytes4 selector;
            assembly {
                selector := mload(add(returndata, 32))
            }
            selector = selector & 0xFFFFFFFF; // mask only first 4 bytes

            return selector == HookDataTooLong.selector;

        } else {

            // Valid sizes must succeed
            return success;
        }
    }
}