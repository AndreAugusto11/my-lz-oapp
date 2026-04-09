// SPDX-License-Identifier: MIT
// OpenZeppelin Contracts v4.4.1 (utils/introspection/IERC165.sol)

pragma solidity ^0.8.24;

interface IQUDONFTToken {
    function mint(address to, uint256 tokenId, uint256 cid) external;
    function burn(uint256 tokenId) external;
    function bridge() external view returns(address);
    function owner() external view returns(address);
    function symbol() external view returns(string memory);
    function name() external view returns(string memory);
    function supportsInterface(bytes4 interfaceId) external view returns (bool);
    function getApproved(uint256 tokenId) external view returns (address);
}