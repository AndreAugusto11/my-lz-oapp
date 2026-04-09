// SPDX-License-Identifier: MIT
// OpenZeppelin Contracts v4.4.1 (utils/introspection/IERC165.sol)

pragma solidity ^0.8.24;

library PairTypes {
    struct PairNFT {
        bool active;
        uint id;
        address evmAddress;
        string collectionCreator;
        string collectionName;
        string antelopeSymbolName;
        string evmSymbol;
        string evmName;
    }
}

interface IPairBridgeRegister {
    // NFT specific
    function getPair(address token) external view returns (PairTypes.PairNFT memory);
    function getPairByAntelopeAccount(string calldata antelope_account_name) external view returns (PairTypes.PairNFT memory);
}