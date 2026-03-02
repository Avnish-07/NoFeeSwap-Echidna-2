// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "../contracts/helpers/CalldataWrapper.sol";
import {InvalidNumberOfShares} from "../contracts/utilities/Errors.sol";

contract EchidnaRandomDonateInvalidSharesTest is CalldataWrapper {

    // if we set shares to 0 or > int128 max, and then return selector != InvalidNumberOfShares.selector, the test will fail
    // fuzzable variables
    uint256 public poolId;
    int256 public shares;
    uint256 public hookLen;
    uint256 public content;

    // helper function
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

// build calldata for _readDonateInput
    function buildCalldata() internal view returns (bytes memory) {

        uint256 safeLen = hookLen % 4; // avoid huge memory
        bytes memory hookBytes = encodeHookData(safeLen, content);

        uint256 staticSize = 3 * 32;   
        uint256 pointer = staticSize; // pointer to start of dynamic data (hookBytes)

        return abi.encodePacked(
            bytes4(keccak256("_readDonateInput()")),
            poolId,
            shares,
            pointer,
            hookBytes.length,
            hookBytes
        );
    }

    function echidna_invalid_shares_only() public returns (bool) {

        bytes memory data = buildCalldata();

        (bool success, bytes memory returndata) = address(this).call(data);

        // Check if shares is invalid
        bool invalid = (shares == 0 || shares > type(int128).max || shares < -int128(type(int128).max));

        if (invalid) {
            if (success) return false;
            if (returndata.length < 4) return false;

            bytes4 selector;
            assembly {
                selector := mload(add(returndata, 32))
            }

            selector = selector & 0xFFFFFFFF; // mask only first 4 bytes

            return selector == InvalidNumberOfShares.selector;
        } else {
            return success;
        }
    }
}