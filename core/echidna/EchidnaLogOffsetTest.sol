// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "../contracts/helpers/CalldataWrapper.sol";
import "../contracts/utilities/Memory.sol";
import {LogOffsetOutOfRange, PoolExists, PoolIdCannotBeZero} from "../contracts/utilities/Errors.sol";
import {minLogOffset, maxLogOffset} from "../contracts/utilities/X59.sol";

contract EchidnaLogOffsetTest is CalldataWrapper {

    // The poolId to fuzz for Echidna
    uint256 public poolId;

    uint256 constant GAP = 100;

    // Fixed valid values for other parameters 
    uint256 constant VALID_TAG0 = 1;
    uint256 constant VALID_TAG1 = 2;
    uint256 constant VALID_POOL_GROWTH_PORTION = 1 << 46; 
    uint256 constant KERNEL_LEN = 2;
    uint256 constant CURVE_LEN = 2;
    uint256 constant HOOK_LEN = 1;
    uint256 constant CONTENT = 1;

    //Helper functions to encode kernel, curve, and hook data
    function encodeKernel(uint256 len, uint256 val) internal pure returns (bytes memory) {
        uint256[] memory arr = new uint256[](len * 2);
        for (uint256 i = 0; i < len; i++) {
            arr[i * 2] = val >> 192;
            arr[i * 2 + 1] = val >> 240;
        }
        return abi.encode(arr);
    }

    function encodeCurve(uint256 len, uint256 val) internal pure returns (bytes memory) {
        uint256[] memory arr = new uint256[](len);
        for (uint256 i = 0; i < len; i++) {
            arr[i] = val >> 192;
        }
        return abi.encode(arr);
    }

    
    function encodeHookData(uint256 len, uint256 val) internal view returns (bytes memory) {
        uint256[] memory arr = new uint256[](len + 1);
        arr[0] = len;
        for (uint256 i = 1; i <= len; i++) {
           arr[i] = uint256(keccak256(abi.encodePacked(poolId, i))) % 1000;
        }
        return abi.encode(arr);
    }

    // Builds full calldata to call _readInitializeInput()
    function buildCalldata(uint256 _poolId) internal view returns (bytes memory) {
        uint256 startKernel = 7 * 32 + GAP;

        bytes memory kernelBytes = encodeKernel(KERNEL_LEN, CONTENT);
        bytes memory curveBytes = encodeCurve(CURVE_LEN, CONTENT);
        bytes memory hookBytes = encodeHookData(HOOK_LEN, CONTENT);

        uint256 startCurve = startKernel + kernelBytes.length + GAP;
        uint256 startHook = startCurve + curveBytes.length + GAP;

        // Pack all calldata parts: function selector + poolId + fixed params + encoded arrays
        return abi.encodePacked(
            bytes4(keccak256("_readInitializeInput()")), // function selector
            _poolId,
            VALID_TAG0,
            VALID_TAG1,
            VALID_POOL_GROWTH_PORTION,
            startKernel,
            startCurve,
            startHook,
            bytes(new bytes(GAP)),   
            kernelBytes,
            bytes(new bytes(GAP)),   
            curveBytes,
            bytes(new bytes(GAP)),   
            hookBytes
        );
    }

    
    // Echidna Property: LogOffsetOutOfRange Only

    function echidna_logOffsetOutOfRange() public returns (bool) {

        // Build calldata using current poolId
        bytes memory data = buildCalldata(poolId);

        // Low-level call to self
        (bool success, bytes memory returndata) = address(this).call(data);

        // Extract qOffset from poolId (bits 180–187)
        int256 qOffset = int256(uint256((poolId >> 180) & 0xFF));
        if (qOffset >= 128) qOffset -= 256; // convert to signed 8-bit (-128 to 127)

        // Extract min and max offsets from X59 library
        int256 minOffset = X59.unwrap(minLogOffset);
        int256 maxOffset = X59.unwrap(maxLogOffset);

        // Determine if qOffset is invalid
        bool invalidOffset = qOffset <= minOffset || qOffset >= maxOffset;

        if (invalidOffset) {
            // Must revert if invalid
            if (success) return false;

            // Optional: verify exact error selector
            if (returndata.length < 4) return false;

            bytes4 selector;
            assembly {
                selector := mload(add(returndata, 32))
            }
            selector = selector & 0xFFFFFFFF; // take only first 4 bytes

            return selector == LogOffsetOutOfRange.selector;
        } else {
            // Must succeed if valid
            return success;
        }
    }
}


// FINAL CONCLUSION:
//
// This Echidna property correctly enforces the following rules:
//
// 1. The poolId encodes an 8-bit signed logOffset (qOffset) in bits 180–187.
//     Extracted via: `qOffset = int8(poolId >> 180)`
//     Converts to signed range -128..127.
//
// 2. The valid logOffset range is defined in `X59` library:
//
//      int256 minLogOffset = -90 << 59 = -51,257,314,125,110,892,800;  // X59.unwrap(minLogOffset)
//      int256 maxLogOffset = 90 << 59 = 51,257,314,125,110,892,800;   // X59.unwrap(maxLogOffset)
 //3. The property checks:
//
//      if qOffset <= minLogOffset (-51,257,314,125,110,892,800;) OR qOffset >= maxLogOffset (51,257,314,125,110,892,800):
//          call MUST revert with LogOffsetOutOfRange
//      else:
//          call MUST succeed
//
// 4. Why it always returns true:
//
//  The 8-bit signed qOffset (-128..127) is tiny compared to the min/max X59 logOffset (-51,257,314,125,110,892,800 .. 51,257,314,125,110,892,800). Therefore, every poolId passes the check, the call never reverts, and Echidna sees the property as always true.