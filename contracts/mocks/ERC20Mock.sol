// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.24;

import { ERC20 } from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import { IERC20 } from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import { ERC165 } from "@openzeppelin/contracts/utils/introspection/ERC165.sol";
import { Ownable } from "@openzeppelin/contracts/access/Ownable.sol";
import { IQUDOToken } from "../interfaces/IQUDOToken.sol";
import "../interfaces/Errors.sol";

contract ERC20Mock is ERC20, ERC165, Ownable {
    address public bridge;
    bool blockMint;

    constructor(
        string memory _name, 
        string memory _symbol,
        address _bridge
    ) 
        ERC20(_name, _symbol) 
        Ownable(msg.sender)
    {
        bridge = _bridge;
        blockMint = false;
    }

    function mint(address to, uint256 amount)
        external
        onlyBridgeOrOwner
    {
        require(!blockMint, 'Mint blocked');
        _mint(to, amount);
    }

    /**
     * @notice Burn tokens.
     * @dev Only Owner and Bridge can call.
     */
    function burn(address from, uint256 amount)
        external
        onlyBridgeOrOwner
    {
        _burn(from, amount);
    }

    /**
     * @dev [Auth 1] Convenience function for transferring the Bridge
     * @param newBridge The address to be granted the BRIDGE_ROLE.
     */
    function transferBridgeRole(address newBridge)
        external
        onlyOwner
    {
        bridge = newBridge;
    }

    function setBlockMint(bool state)
        external
        onlyBridgeOrOwner
    {
        blockMint = state;
    }

    /**
     * @dev Custom modifier that checks if `msg.sender` is either
     *      Bridge or Owner
     */
    modifier onlyBridgeOrOwner() {
        if(msg.sender != bridge && msg.sender != owner())
            revert Unauthorized();
        _;
    }

    // Override supportsInterface to register the interface
    function supportsInterface(bytes4 interfaceId) public view virtual override returns (bool) {
        return
            interfaceId == type(IQUDOToken).interfaceId ||
            interfaceId == type(IERC20).interfaceId ||
            //interfaceId == type(IOFTCore).interfaceId ||
            super.supportsInterface(interfaceId);
    }

    function getInterfaceId() public view virtual returns (bytes4) {
        //return type(IERC20).interfaceId;
        return type(IQUDOToken).interfaceId;
    }
}
