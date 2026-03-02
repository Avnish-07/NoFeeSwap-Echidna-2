// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "../contracts/helpers/CalldataWrapper.sol";
import {InvalidGrowthPortion} from "../contracts/utilities/Errors.sol";
import {oneX47,X47} from "../contracts/utilities/X47.sol";

contract EchidnaModifyPoolGrowthPortionTest is CalldataWrapper {

    // fuzzed variables
    uint256 public poolId;
    // If we set portion=X47.unwrap(oneX47) + 1 and then return selector != InvalidGrowthPortion.selector, the test will fail
    uint256 public portion;

    // Helper function to build calldata for _readModifyPoolGrowthPortionInput
    function buildCalldata() internal view returns (bytes memory) {
        return abi.encodePacked(
            bytes4(keccak256("_readModifyPoolGrowthPortionInput()")),
            poolId,
            portion
        );
    }

    function echidna_invalidGrowthPortion() public returns (bool) {

        bytes memory data = buildCalldata();
        (bool success, bytes memory returndata) = address(this).call(data);

        bool invalid = X47.wrap(portion) > oneX47;

        if (invalid) {

            // Must revert
            if (success) return false;

            if (returndata.length < 4) return false;

            bytes4 selector;
            assembly {
                selector := mload(add(returndata, 32))
            }

            selector = selector & 0xFFFFFFFF; // mask first 4 bytes

            return selector == InvalidGrowthPortion.selector;

        } else {

            // Must succeed for valid growth portion
            return success;
        }
    }
}