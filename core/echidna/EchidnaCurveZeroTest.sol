// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "../contracts/helpers/CalldataWrapper.sol";
import "../contracts/utilities/Errors.sol";
import {CurveLengthIsZero} from "../contracts/utilities/Errors.sol";

contract EchidnaCurveZeroTest is CalldataWrapper {

    // Fuzzed variable for curve length
    // If curveLength=0 and we do return selector != CurveLengthIsZero.selector then the test will fail
    uint256 public curveLength;

    // Constants for other fixed inputs
    uint256 constant VALID_POOL_ID = 1 << 200;
    uint256 constant GAP = 100;
    uint256 constant TAG0 = 1;
    uint256 constant TAG1 = 2;
    uint256 constant KERNEL_LEN = 2;
    uint256 constant HOOK_LEN = 1;
    uint256 constant CONTENT = 1;

    // Helper functions
    function encodeKernel(uint256 len, uint256 val) internal pure returns (bytes memory) {
        bytes memory data = new bytes(len * 32);
        for (uint256 i = 0; i < len; i++) {
            assembly { mstore(add(add(data, 32), mul(i, 32)), val) }
        }
        return data;
    }

    function encodeCurve(uint256 len, uint256 val) internal pure returns (bytes memory) {
        bytes memory data = new bytes(len * 32);
        for (uint256 i = 0; i < len; i++) {
            assembly { mstore(add(add(data, 32), mul(i, 32)), val) }
        }
        return data;
    }

    function encodeHookData(uint256 len) internal view returns (bytes memory) {
    bytes memory data = new bytes(len * 32);
    for (uint256 i = 0; i < len; i++) {
        uint256 val = uint256(keccak256(abi.encodePacked(block.timestamp, curveLength, i))) & type(uint256).max;
        assembly { mstore(add(add(data, 32), mul(i, 32)), val) }
    }
    return data;
}

    // Build calldata
    function buildCalldata() internal view returns (bytes memory) {
        uint256 startKernel = 7 * 32 + GAP;

        bytes memory kernelBytes = encodeKernel(KERNEL_LEN, CONTENT);
        bytes memory curveBytes = encodeCurve(curveLength, CONTENT); // Fuzzed
        bytes memory hookBytes = encodeHookData(HOOK_LEN);

        uint256 startCurve = startKernel + kernelBytes.length + GAP;
        uint256 startHook = startCurve + curveBytes.length + GAP;

        return abi.encodePacked(
            bytes4(keccak256("_readInitializeInput()")),
            VALID_POOL_ID,
            TAG0,
            TAG1,
            uint256(1), // fixed poolGrowthPortion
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
    function echidna_curveZero() public returns (bool) {
        bytes memory data = buildCalldata();
        (bool success, bytes memory returndata) = address(this).call(data);

        bool isZero = curveLength == 0; // invalid if curve length is zero

        if (isZero) {
            // Must revert if functions run but curve length is zero
            if (success) return false;

            if (returndata.length < 4) return false;

            bytes4 selector;
            assembly { selector := mload(add(returndata, 32)) }
            selector = selector & 0xFFFFFFFF; // mask only first 4 bytes

            return selector == CurveLengthIsZero.selector;
        } else {
             // For non-zero curve, call must succeed
            return success;
        }
    }
}