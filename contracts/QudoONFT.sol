// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import { Ownable2Step, Ownable } from "@openzeppelin/contracts/access/Ownable2Step.sol";
import { Strings } from "@openzeppelin/contracts/utils/Strings.sol";
import { IQUDOToken } from "./interfaces/IQUDOToken.sol";
import { IONFT721 } from "@layerzerolabs/onft-evm/contracts/onft721/interfaces/IONFT721.sol";
import { ONFT721 } from "@layerzerolabs/onft-evm/contracts/onft721/ONFT721.sol";
import { IERC721 } from "@openzeppelin/contracts/token/ERC721/IERC721.sol";
import "./interfaces/Errors.sol";


contract QudoONFT is Ownable2Step, ONFT721 {
    using Strings for uint256;
    event  Transfer(address indexed to, uint256 amount);
    event  Burn(address indexed from, uint256 amount);
    event  BridgeRoleTransferred(address previousBridge, address newBridge);

    address public bridge;

    // tokenId => content identifier (CID)
    mapping (uint256 => string) private _cid;

    constructor(
        string memory _name,
        string memory _symbol,
        address _lzEndpoint,
        address _bridge
    )
        ONFT721(_name, _symbol, _lzEndpoint, msg.sender)
    {
        bridge = _bridge;
    }

    /**
     * @notice Mint tokens.
     * @dev Only Owner and Bridge can call.
     */
    function mint(address to, uint256 _tokenId, string calldata cid)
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
    function burn(uint256 _tokenId)
        external
        onlyBridgeOrOwner
    {
        _burn(_tokenId);
        delete _cid[_tokenId];
    }

    /**
     * @dev [Auth 1] Convenience function for transferring the Bridge
     * @param newBridge The address to be granted the BRIDGE_ROLE.
     */
    function transferBridgeRole(address newBridge)
        external
        onlyOwner
    {
        address previous = bridge;
        bridge = newBridge;
        emit BridgeRoleTransferred(previous, newBridge);
    }

    // Override tokenURI to return the CID as a string
    /** 
     * @dev Returns the token URI for a given token ID.
     *      The URI is constructed by concatenating the base URI and the CID associated with the token ID.
     * @param tokenId The ID of the token for which to retrieve the URI.
     * @return A string representing the token URI, which includes the CID.
     */
    function tokenURI(uint256 tokenId) public view override returns (string memory) {
        _requireOwned(tokenId);
        string memory baseURI = _baseURI();
        string memory cid = _cid[tokenId];
        return bytes(baseURI).length > 0 ? string.concat(baseURI, cid) : "";
    }

    function transferOwnership(address newOwner) public override(Ownable2Step, Ownable) onlyOwner {
        Ownable2Step.transferOwnership(newOwner);
    }

    function _transferOwnership(address newOwner) internal override(Ownable2Step, Ownable) {
        Ownable2Step._transferOwnership(newOwner);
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
            interfaceId == type(IERC721).interfaceId ||
            interfaceId == type(IONFT721).interfaceId ||
            super.supportsInterface(interfaceId);
    }
}