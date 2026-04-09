// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import { Ownable2Step, Ownable } from "@openzeppelin/contracts/access/Ownable2Step.sol";
import { IQUDONFTToken } from "./interfaces/IQUDONFTToken.sol";
import { PairTypes } from "./interfaces/ITokenBridge.sol";
import "./interfaces/Errors.sol";

contract PairBridgeNFTRegister is Ownable2Step {
    event  RegistrationRequested(uint request_id, address requestor, address indexed token, string symbol, string name);
    event  RegistrationRequestSigned(uint request_id, address indexed token, string antelope_account, string antelope_symbol, string evmSymbol, string evmName);
    event  RegistrationRequestApproved(uint request_id, address indexed token, string antelope_account, string antelope_name, string symbol, string name);
    event  RegistrationRequestDeleted(uint request_id, address indexed token, string antelope_account);
    event  PairPaused(uint pair_id, address indexed evm_token, string evmSymbol, string evmName, string antelope_account);
    event  PairAdded(uint pair_id, address indexed evm_token, string evmSymbol, string evmName, string antelope_account, string antelope_symbol);
    event  PairUnpaused(uint pair_id, address indexed evm_token, string evmSymbol, string evmName, string antelope_account);
    event  PairDeleted(uint pair_id, address indexed evm_token, string evmSymbol, string evmName, string antelope_account);
    event  MaxRequestsPerRequestorSet(uint8 previousMaxRequests, uint8 newMaxRequests);
    event  RequestValiditySecondsSet(uint previousRequestValiditySeconds, uint newRequestValiditySeconds);
    event  AntelopeBridgeEvmAddressSet(address previousAntelopeBridgeEvmAddress, address newAntelopeBridgeEvmAddress);

    bytes4 public constant INTERFACE_ID_ERC165 = 0x01ffc9a7;

    uint request_id;
    uint pair_id;

    struct Request {
        uint id;
        address sender;
        address evmAddress;
        uint timestamp;
        string collectionCreator;
        string collectionName;
        string antelopeSymbolName;
        string evmSymbol;
        string evmName;
    }

    PairTypes.PairNFT[] public pairs;
    Request[] public requests;
    mapping(address => uint) public request_counts;
    uint public request_validity_seconds;
    uint8 public max_requests_per_requestor;
    uint16 public max_requests;
    address public antelope_bridge_evm_address;

    constructor(address _antelope_bridge_evm_address, uint8 _max_requests_per_requestor, uint _request_validity_seconds) Ownable(msg.sender) {
        pair_id = 1;
        request_id = 1;
        max_requests = 100;
        antelope_bridge_evm_address = _antelope_bridge_evm_address;
        max_requests_per_requestor = _max_requests_per_requestor;
        request_validity_seconds = _request_validity_seconds;
    }

    receive() external payable {
        (bool success, ) = antelope_bridge_evm_address.call{value: msg.value}("");
        require(success, "Transfer failed");
    }

    fallback() external payable {
        (bool success, ) = antelope_bridge_evm_address.call{value: msg.value}("");
        require(success, "Transfer failed");
    }

    modifier onlyBridge() {
        if(antelope_bridge_evm_address != msg.sender)
            revert Unauthorized();
        _;
    }

    // SETTERS
    function setMaxRequests(uint16 _max_requests) external onlyOwner {
        max_requests = _max_requests;
    }
    function setMaxRequestsPerRequestor(uint8 _max_requests_per_requestor) external onlyOwner {
        uint8 previous = max_requests_per_requestor;
        max_requests_per_requestor = _max_requests_per_requestor;
        emit MaxRequestsPerRequestorSet(previous, _max_requests_per_requestor);
    }

    function setRequestValiditySeconds(uint _request_validity_seconds) external onlyOwner {
        uint previous = request_validity_seconds;
        request_validity_seconds = _request_validity_seconds;
        emit RequestValiditySecondsSet(previous, _request_validity_seconds);
    }

    function setAntelopeBridgeEvmAddress(address _antelope_bridge_evm_address) external onlyOwner {
        address previous = antelope_bridge_evm_address;
        antelope_bridge_evm_address = _antelope_bridge_evm_address;
        emit AntelopeBridgeEvmAddressSet(previous, _antelope_bridge_evm_address);
    }

    // GETTERS
    function _getPair(uint id) internal view returns (PairTypes.PairNFT storage) {
        uint lenght = pairs.length;
        for(uint i = 0; i < lenght; ++i){
            if(id == pairs[i].id){
                return pairs[i];
            }
        }
        revert PairNotFound();
    }

    function getPair(address token) external view returns (PairTypes.PairNFT memory) {
        uint lenght = pairs.length;
        for(uint i = 0; i < lenght; ++i){
            if(token == pairs[i].evmAddress){
                return pairs[i];
            }
        }
        revert PairNotFound();
    }

    function getPairByAntelopeAccount(string calldata _antelope_account_name) external view returns (PairTypes.PairNFT memory) {
        uint lenght = pairs.length;
        bytes32 account_name = keccak256(abi.encodePacked(_antelope_account_name));
        for(uint i = 0; i < lenght; ++i){
            if(account_name == keccak256(abi.encodePacked(pairs[i].collectionName))){
                return pairs[i];
            }
        }
        revert PairNotFound();
    }

    // REQUEST   ================================================================ >

    // Let token owners ask for registration of their pairs
    // returns the uint request id
    function requestRegistration (IQUDONFTToken token) external returns(uint) {

        if(request_counts[msg.sender] >= max_requests_per_requestor)
            revert MaxRequestorRequests();

        _removeOutdatedRegistrationRequests(); // Remove outdated registrations as new one are added...

        if(requests.length >= max_requests)
            revert MaxRequests();

        // Check pair for this token does not already exist
        if(_tokenPairExists(address(token)))
            revert PairTokenRegisted();
        if(_tokenPairRegistrationExists(address(token)))
            revert PairTokenPending();

        // Check ERC721Bridgeable compliance
        if(!_isERC721Bridgeable(token))
            revert NotERC721();

        // Check sender is owner (after ERC721Brigeable check to make sure the token is ownable)
        address owner = token.owner();
        if(msg.sender != owner)
            revert NotTokenOwner();

        string memory evmSymbol = token.symbol();
        string memory evmName = token.name();

        // Add a token pair registration request
        requests.push(Request(request_id, msg.sender, address(token), block.timestamp, "", "", "", evmSymbol, evmName ));
        emit RegistrationRequested(request_id, msg.sender, address(token), evmSymbol, evmName);
        ++request_id;
        ++request_counts[msg.sender];
        return (request_id - 1); // Owner needs that ID to sign from Antelope next
    }

    // Let Antelope bridge sign request (after verification of the eosio.token token there)
    function signRegistrationRequest (uint id, string calldata _antelope_account_name, string calldata _antelope_issuer_name, string calldata _antelope_symbol) external onlyBridge {
        _removeOutdatedRegistrationRequests();
        if(_antelopeTokenPairExists(_antelope_account_name))
            revert AntelopeAlreadyPaired();
        if(!_isEosioSymbol(_antelope_symbol))
            revert BadAntelopeSymbol();
        if(!_isEosioName(_antelope_account_name))
            revert BadAntelopeAccount();
        uint length = requests.length;
        for(uint i = 0; i < length; ++i){
            if(requests[i].id == id){
               requests[i].collectionName = _antelope_account_name;
               requests[i].antelopeSymbolName = _antelope_symbol;
               requests[i].collectionCreator = _antelope_issuer_name;
               emit RegistrationRequestSigned(requests[i].id, requests[i].evmAddress,  _antelope_account_name, _antelope_symbol, requests[i].evmSymbol, requests[i].evmName);
               return;
            }
        }
        revert RequestNotFound();
    }

    // Let owner or registration sender delete requests
    function removeRegistrationRequest (uint id) external {
        uint length = requests.length;
        for(uint i = 0;i < length; ++i){
            if(requests[i].id == id){
                if(msg.sender != owner() && msg.sender != requests[i].sender)
                    revert OnlyOwnerOrRequestor();
                _removeRegistrationRequest(i);
                break;
            }
        }
    }

    function _removeRegistrationRequest (uint i) internal {
       address sender = requests[i].sender;
       emit RegistrationRequestDeleted(requests[i].id, requests[i].evmAddress,  requests[i].collectionName);
       requests[i] = requests[requests.length-1];
       requests.pop();
       --request_counts[sender];
    }

    function _removeOutdatedRegistrationRequests () internal {
        uint i = 0;
        uint length = requests.length;
        while(i < length){
            if(requests[i].timestamp < block.timestamp - request_validity_seconds){
                _removeRegistrationRequest(i);
                --length;
            } else {
                ++i;
            }
        }
    }

    // Let owner, the prods.evm EVM address, approve pairs, adding them to the registry
    // returns the uint token id
    function approveRegistrationRequest (uint id) external onlyOwner returns(uint) {
        uint length = requests.length;
        for(uint i = 0; i < length; ++i){
            if(requests[i].id == id){
                pairs.push(PairTypes.PairNFT(true, pair_id, requests[i].evmAddress, requests[i].collectionCreator, requests[i].collectionName, requests[i].antelopeSymbolName,  requests[i].evmSymbol, requests[i].evmName));
                emit PairAdded(pair_id, requests[i].evmAddress, requests[i].evmSymbol, requests[i].evmName, requests[i].collectionName, requests[i].antelopeSymbolName);
                request_counts[requests[i].sender]--;
                requests[i] = requests[length - 1];
                requests.pop();
                ++pair_id;
                return (pair_id - 1);
            }
        }
        revert RequestNotFound();
    }

    // TOKEN   ================================================================ >
    function addPair (IQUDONFTToken evm_token, string calldata collectionCreator, string calldata collectionName, string calldata antelopeSymbolName) external onlyOwner returns(uint) {
        // Check ERC721Bridgeable compliance
        if(!_isERC721Bridgeable(evm_token))
            revert NotERC721();

        string memory evmSymbol = evm_token.symbol();
        string memory evmName = evm_token.name();
        pairs.push(PairTypes.PairNFT(true, pair_id, address(evm_token), collectionCreator, collectionName, antelopeSymbolName, evmSymbol, evmName));
        emit PairAdded(pair_id, address(evm_token), evmSymbol, evmName, collectionName, antelopeSymbolName);
        ++pair_id;
        return (pair_id - 1);
    }

    function unpausePair (uint id) external onlyOwner {
        PairTypes.PairNFT storage token = _getPair(id);
        if(token.active)
            return;
        token.active = true;
        emit PairUnpaused(id, token.evmAddress, token.evmSymbol, token.evmName, token.collectionName);
    }

    function pausePair (uint id) external onlyOwner {
        PairTypes.PairNFT storage token = _getPair(id);
        if(!token.active)
            return;
        token.active = false;
        emit PairPaused(id, token.evmAddress, token.evmSymbol, token.evmName, token.collectionName);
    }

    function removePair (uint id) external onlyOwner {
        uint length = pairs.length;
        for(uint i; i < length; ++i){
            if(pairs[i].id == id){
               emit PairDeleted(pairs[i].id, pairs[i].evmAddress, pairs[i].evmSymbol, pairs[i].evmName, pairs[i].collectionName);
               pairs[i] = pairs[length - 1];
               pairs.pop();
               return;
            }
        }
        revert PairNotFound();
    }

    // UTILS   ================================================================ >
    function _isEosioName(string calldata text) internal pure returns (bool) {
        bytes memory b = bytes(text);
        uint slen = b.length;
        if (slen == 0 || slen > 13) {
            return false;
        }

        uint len = slen <= 12 ? slen : 12;
        for (uint i = 0; i < len; ++i) {
            bytes1 c = b[i];
            if (
                (c >= 0x61 && c <= 0x7A) || // 'a'-'z'
                (c >= 0x31 && c <= 0x35) || // '1'-'5'
                (c == 0x2E)                 // '.'
            ) {
                continue;
            } else {
                return false;
            }
        }

        if (slen == 13) {
            bytes1 c = b[12];
            if (
                (c >= 0x61 && c <= 0x6A) || // 'a'-'j'
                (c >= 0x31 && c <= 0x35) || // '1'-'5'
                (c == 0x2E)                 // '.'
            ) {
                return true;
            } else {
                return false;
            }
        }

        return true;
    }

    function _isEosioSymbol(string calldata text) internal pure returns (bool) {
        bytes memory b = bytes(text);
        uint len = b.length;
        if (len == 0 || len > 7) {
            return false;
        }
        for (uint i = 0; i < len; ++i) {
            bytes1 c = b[i];
            if (c < 0x41 || c > 0x5A) { // not 'A'-'Z'
                return false;
            }
        }
        return true;
    }

    function _isERC721Bridgeable(IQUDONFTToken token) internal view returns(bool) {
        try token.supportsInterface(INTERFACE_ID_ERC165) returns (bool isSupported) {
            return isSupported;
        } catch {
            return false;
        }
    }
    function _antelopeTokenPairExists(string calldata account_name) internal view returns (bool) {
        bytes32 account =  keccak256(abi.encodePacked(account_name));
        uint plength = pairs.length;
        for(uint i = 0; i < plength; ++i){
            if(account == keccak256(abi.encodePacked(pairs[i].collectionName)) ){
                return true;
            }
        }
        uint rlength = requests.length;
        for(uint k = 0; k < rlength; ++k){
            if(account == keccak256(abi.encodePacked(requests[k].collectionName)) ){
                return true;
            }
        }
        return false;
    }
    function _tokenPairExists(address token) internal view returns (bool) {
        uint length = pairs.length;
        for(uint i = 0; i < length; ++i){
            if(token == pairs[i].evmAddress){
                return true;
            }
        }
        return false;
    }
    function _tokenPairRegistrationExists(address token) internal view returns (bool) {
        uint length = requests.length;
        for(uint i = 0; i < length; ++i){
            if(token == requests[i].evmAddress){
                return true;
            }
        }
        return false;
    }
}