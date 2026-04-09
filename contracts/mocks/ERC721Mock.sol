// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.24;

import { ERC721 } from "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import { IERC721 } from "@openzeppelin/contracts/token/ERC721/IERC721.sol";
import { ERC165 } from "@openzeppelin/contracts/utils/introspection/ERC165.sol";
import { Ownable } from "@openzeppelin/contracts/access/Ownable.sol";
import { IQUDONFTToken } from "../interfaces/IQUDONFTToken.sol";
import "../interfaces/Errors.sol";

contract ERC721Mock is ERC721, Ownable {
    address public bridge;
    bool blockMint;

    // tokenId => content identifier (CID)
    mapping (uint256 => uint256) private _cid;

    constructor(
        string memory _name, 
        string memory _symbol,
        address _bridge
    ) 
        ERC721(_name, _symbol) 
        Ownable(msg.sender)
    {
        bridge = _bridge;
        blockMint = false;
    }

    function mint(address to, uint256 _tokenId, uint256 cid)
            external
            onlyBridgeOrOwner
    {
        _mint(to, _tokenId);
        _cid[_tokenId] = cid;
    }

    /**
     * @notice Burn tokens.
     * @dev Only Owner and Bridge can call.
     */
    function burn(uint256 tokenId)
        external
        onlyBridgeOrOwner
    {
        _burn(tokenId);
        delete _cid[tokenId];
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
            interfaceId == type(IQUDONFTToken).interfaceId ||
            interfaceId == type(IERC721).interfaceId ||
            //interfaceId == type(IOFTCore).interfaceId ||
            super.supportsInterface(interfaceId);
    }

    function getInterfaceId() public view virtual returns (bytes4) {
        //return type(IERC721).interfaceId;
        return type(IQUDONFTToken).interfaceId;
    }
}
