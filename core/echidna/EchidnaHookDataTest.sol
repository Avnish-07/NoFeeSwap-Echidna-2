// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "../contracts/helpers/CalldataWrapper.sol";
import {HookDataTooLong} from "../contracts/utilities/Errors.sol";

contract EchidnaHookDataTest is CalldataWrapper {
    
    // FUZZED VARIABLES
    
    uint256 public hookDataByteCount; 
    uint256 public content; 

    
    // FIXED CONSTANTS
    
    uint256 constant POOL_ID = 123;
    uint256 constant TAG0 = 111;
    uint256 constant TAG1 = 222;
    uint256 constant PORTION = 500;
    uint256 constant KERNEL_LENGTH = 2;
    uint256 constant CURVE_LENGTH = 3;
    uint256 constant GAP = 100;

    
    // Helper functions to generate kernel, curve, and hook data
    
    function generateKernelCompact(
        uint256 length,
        uint256 seed
    ) internal pure returns (bytes memory) {
        bytes memory arr = new bytes(length * 64); // 2 * uint256 per breakpoint
        for (uint256 i = 0; i < length; i++) {
            assembly {
                let ptr := add(add(arr, 32), mul(i, 64))
                mstore(ptr, seed)
                mstore(add(ptr, 32), seed)
            }
        }
        return arr;
    }

    
    function generateCurve(
        uint256 length,
        uint256 seed
    ) internal pure returns (bytes memory) {
        bytes memory arr = new bytes(length * 32);
        for (uint256 i = 0; i < length; i++) {
            assembly {
                mstore(add(add(arr, 32), mul(i, 32)), seed)
            }
        }
        return arr;
    }

    
    function generateHookBytes(
        uint256 byteLen,
        uint256 seed
    ) internal pure returns (bytes memory) {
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
   function echidna_initialize_hook_data_too_long_only() public returns (bool) {
    uint256 actualHookLen = hookDataByteCount % 70000; // allow > 65535

    bytes memory kernelCompactBytes = generateKernelCompact(KERNEL_LENGTH, content);
    bytes memory curveBytes = generateCurve(CURVE_LENGTH, content);
    bytes memory hookBytes = generateHookBytes(actualHookLen, content);

    // Calculate memory offsets
    uint256 startOfKernelCompact = 7 * 32 + GAP;
    uint256 startOfCurve = startOfKernelCompact + kernelCompactBytes.length + GAP;
    uint256 startOfHook = startOfCurve + curveBytes.length + GAP;

    // Construct calldata
    bytes memory data = abi.encodePacked(
        bytes4(keccak256("_readInitializeInput()")),
        POOL_ID,
        TAG0,
        TAG1,
        PORTION,
        startOfKernelCompact,
        startOfCurve,
        startOfHook,
        new bytes(GAP),
        kernelCompactBytes,
        new bytes(GAP),
        curveBytes,
        new bytes(GAP),
        hookBytes
    );

    
    (bool success, bytes memory returndata) = address(this).call(data);

    bool tooLong = actualHookLen > type(uint16).max;

    if (tooLong) {
        // MUST revert
        if (success) return false;

        if (returndata.length < 4) return false;

        bytes4 selector;
        assembly {
            selector := mload(add(returndata, 32)) // data starts after 32-byte length
        }
        selector = selector & 0xFFFFFFFF;

        return selector == HookDataTooLong.selector;
    } else {
        // Valid hookData must succeed
        return success;
    }
}
}
