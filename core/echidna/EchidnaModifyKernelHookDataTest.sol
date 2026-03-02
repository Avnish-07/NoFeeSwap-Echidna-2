// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "../contracts/helpers/CalldataWrapper.sol";
import {HookDataTooLong} from "../contracts/utilities/Errors.sol";

contract EchidnaModifyKernelHookDataTest is CalldataWrapper {

    // FUZZED VARIABLES
    // If we set hookDataByteCount=65536 and then set  return selector != HookDataTooLong.selector, the test will fail
    uint256 public hookDataByteCount;  // fuzzed
    uint256 public kernelLength;       // fuzzed
    uint256 public content;            // fuzzed


    
    // Helper functionsto generate kernel compact and hook data
    function generateKernelCompactBytes(uint256 length, uint256 seed)
        internal
        pure
        returns (bytes memory)
    {
        bytes memory data = new bytes(length * 64); // 2 uint256 per breakpoint
        for (uint256 i = 0; i < length; i++) {
            assembly {
                let ptr := add(add(data, 32), mul(i, 64))
                mstore(ptr, seed)
                mstore(add(ptr, 32), seed)
            }
        }
        return data;
    }


    function generateHookBytes(uint256 byteLen, uint256 seed)
        internal
        pure
        returns (bytes memory)
    {
        bytes memory data = new bytes(byteLen + 32); // +32 for length slot
        assembly {
            mstore(add(data, 32), byteLen)
        }
        for (uint256 i = 0; i < byteLen; i += 32) {
            bytes32 value = keccak256(abi.encode(seed, i));
            assembly {
                mstore(add(add(data, 64), i), value)
            }
        }
        return data;
    }


    // Echidna Property
    function echidna_modify_kernel_hook_data_too_long_only() public returns (bool) {

        // Bound kernelLength and hookDataByteCount to avoid OOG but allow > uint16
        uint256 actualKernelLength = kernelLength % 10 + 1; 
        uint256 actualByteLen = hookDataByteCount % 70000;// 70k so bytes range will be 0-69999

        bytes memory kernelCompactBytes = generateKernelCompactBytes(actualKernelLength, content);
        bytes memory hookBytes = generateHookBytes(actualByteLen, content);

        // Construct calldata for _readModifyKernelInput
        bytes memory data = abi.encodeWithSelector(
            bytes4(keccak256("_readModifyKernelInput()")),
            123,                        // its poolId
            kernelCompactBytes,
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
            selector = selector & 0xFFFFFFFF;

            return selector == HookDataTooLong.selector;
        } else {
            // Valid sizes must succeed
            return success;
        }
    }
}