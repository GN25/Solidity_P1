// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;


/// @title Hello World contract in Solidity
/// @author GN25
/// @notice stores a greeting message and implements methods to alter/retrieve it
/// @dev simple example for learning purposes
contract HelloSolidity{

    string public greet = "Hello, Solidity!";

    /// @notice changes the greet variable value given a string
    /// @dev typical setter for a variable
    /// @param _greet new value for the greeting
    function setGreet(string memory _greet) public {
        greet = _greet;
    }

    /// @notice returns the greet value
    /// @dev simple getter for a variable
    /// @return the current greeting message
    function getGreet() public view returns(string memory){
        return greet;
    }

}