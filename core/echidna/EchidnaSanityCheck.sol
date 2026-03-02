// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

contract EchidnaSanityCheck {
    int256 public x;

    // Fuzzable input
    function setX(int256 _x) public {
        x = _x;
    }

    function echidna_xNonNegative() public view returns (bool) {
        return x >= 0;
    }
}