// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "../contracts/helpers/CalldataWrapper.sol";
import "../contracts/utilities/Memory.sol";
import {
  PoolExists,
  LogOffsetOutOfRange,
  TagsOutOfOrder,
  InvalidGrowthPortion,
  LogPriceOutOfRange,
  InvalidNumberOfShares,
  CurveLengthIsZero,
  PoolIdCannotBeZero,
  HookDataTooLong
} from "../contracts/utilities/Errors.sol";

contract EchidnaTagsoutofOrderTest is CalldataWrapper {

    // Fuzzed state variables
    uint256 public tag0;
    uint256 public tag1;
     
    // Constants
    uint256 constant GAP = 100;
    uint256 constant VALID_POOL_ID = 1 << 200;

    
     //Helper functions
    function encodeKernel(uint256 len, uint256 val)
        internal pure returns (bytes memory)
    {
        uint256[] memory arr = new uint256[](len * 2);
        for (uint256 i = 0; i < len; i++) {
            arr[i * 2] = val >> 192;
            arr[i * 2 + 1] = val >> 240;
        }
        return abi.encode(arr);
    }

    function encodeCurve(uint256 len, uint256 val)
        internal pure returns (bytes memory)
    {
        uint256[] memory arr = new uint256[](len);
        for (uint256 i = 0; i < len; i++) {
            arr[i] = val >> 192;
        }
        return abi.encode(arr);
    }

function encodeHookData(uint256 len, uint256 val) 
    internal view returns (bytes memory) 
{
    uint256[] memory arr = new uint256[](len + 1);

    // Keep length as first element
    arr[0] = len;

    // Fill the rest with semi-random values based on tags
    for (uint256 i = 1; i <= len; i++) {
        // Arbitrary, non-strict values
        arr[i] = val 
            + uint256(keccak256(abi.encodePacked(tag0, tag1, i))) % 100;
    }

    return abi.encode(arr);
}

    // Build calldata for _readInitializeInput 
    function buildCalldata(uint256 _tag0, uint256 _tag1)
        internal view returns (bytes memory)
    {
        uint256 portion = 0;
        uint256 content = 1;
        uint256 kernelLen = 2;
        uint256 curveLen = 2;
        uint256 hookLen = 1;

        uint256 startKernel = 7 * 32 + GAP;

        bytes memory kernelBytes = encodeKernel(kernelLen, content);
        bytes memory curveBytes = encodeCurve(curveLen, content);
        bytes memory hookBytes = encodeHookData(hookLen, content);

        uint256 startCurve = startKernel + kernelBytes.length + GAP;
        uint256 startHook = startCurve + curveBytes.length + GAP;

        //Pack all calldata parts      
        return abi.encodePacked(
            bytes4(keccak256("_readInitializeInput()")),
            VALID_POOL_ID,
            _tag0,
            _tag1,
            portion,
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

    // PROPERTY: Tags Only
   
     function echidna_tagsOutOfOrder() public returns (bool) {
    // Build calldata for current tag0/tag1
    bytes memory data = buildCalldata(tag0, tag1);

    // Low-level call
    (bool success, bytes memory returndata) = address(this).call(data);

    bool invalid = (tag1 <= tag0); // invalid tags

    if (invalid) {
        // Must revert
        if (success) return false; // failed, should have reverted

        // check exact error selector
        if (returndata.length < 4) return false;

        bytes4 selector;
        assembly {
            selector := mload(add(returndata, 32))
        }
        selector = selector & 0xFFFFFFFF; // mask only first 4 bytes

        return selector == TagsOutOfOrder.selector;
    } else {
        // Valid tags: must succeed
        return success;
    }
}
}