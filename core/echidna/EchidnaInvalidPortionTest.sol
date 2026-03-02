// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "../contracts/helpers/CalldataWrapper.sol";
import "../contracts/utilities/Errors.sol";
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
import {X47, oneX47} from "../contracts/utilities/X47.sol";
contract EchidnaInvalidPortionTest is CalldataWrapper {
    // Fuzzed state variable
    // if portion=X47.unwrap(oneX47) + 1 and we do  return selector != InvalidGrowthPortion.selector then the test will fail 
    uint256 public portion;

    // Constants
    uint256 constant VALID_POOL_ID = 1 << 200;
    uint256 constant GAP = 100;
    uint256 constant TAG0 = 1;
    uint256 constant TAG1 = 2;


    // Helper functions to generate calldata
    function encodeKernel(uint256 len, uint256 content) internal pure returns (bytes memory) {
        bytes memory data = new bytes(len * 32); // 32 bytes per element
        for (uint256 i = 0; i < len; i++) {
            assembly { mstore(add(add(data, 32), mul(i, 32)), content) }
        }
        return data;
    }

    function encodeCurve(uint256 len, uint256 content) internal pure returns (bytes memory) {
        bytes memory data = new bytes(len * 32);
        for (uint256 i = 0; i < len; i++) {
            assembly { mstore(add(add(data, 32), mul(i, 32)), content) }
        }
        return data;
    }

     function encodeHookData(uint256 len, uint256 content) internal view returns (bytes memory) {
    bytes memory data = new bytes(len * 32);

    // simple seed: portion + block.timestamp + msg.sender
    uint256 seed = uint256(keccak256(abi.encodePacked(portion, block.timestamp, msg.sender)));

    for (uint256 i = 0; i < len; i++) {

        uint256 randomValue = (seed + i * 101) % 1000; // small number will not break offsets

        
        assembly { 
            mstore(add(add(data, 32), mul(i, 32)), add(content, randomValue)) 
        }
    }

    return data;
}

    
    // Build calldata for _readInitializeInput
    function buildCalldata() internal view returns (bytes memory) {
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

        return abi.encodePacked(
            bytes4(keccak256("_readInitializeInput()")), 
            VALID_POOL_ID,  
            TAG0,           
            TAG1,           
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

    
    // Echidna property test
    function echidna_invalidPortion() public returns (bool) {
        bytes memory data = buildCalldata();
        (bool success, bytes memory returndata) = address(this).call(data);

        // Portion is invalid if it exceeds oneX47
        bool invalid = portion > X47.unwrap(oneX47);

        if (invalid) {
            // Must revert for invalid portion
            if (success) return false;

            if (returndata.length < 4) return false;

            bytes4 selector;
            assembly { selector := mload(add(returndata, 32)) }

            selector = selector & 0xFFFFFFFF; // mask only first 4 bytes

            return selector == InvalidGrowthPortion.selector;
        } else {
            // Must succeed for valid portion
            return success;
        }
    }
}