// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import { Ownable2Step, Ownable } from "@openzeppelin/contracts/access/Ownable2Step.sol";
import { IQUDONFTToken } from "./interfaces/IQUDONFTToken.sol";
import "./interfaces/Errors.sol";
import { IPairBridgeRegister, PairTypes } from "./interfaces/ITokenBridge.sol";

contract TokenNFTBridge is Ownable2Step {

    event  BridgeToAntelopeRequested(uint request_id, address indexed sender, address indexed evm_token, string antelope_token, uint256 tokenId, string recipient);
    event  BridgeToAntelopeSucceeded(uint request_id, address indexed sender, string antelope_token, uint256 tokenId, string recipient);
    event  BridgeFromAntelopeSucceeded(address indexed recipient, address indexed evm_token, uint256 tokenId);
    event  BridgeFromAntelopeFailed(address indexed recipient, address indexed evm_token, uint256 tokenId, string refund_account);
    event  BridgeFromAntelopeRefunded(uint refund_id);
    event  FeeSet(uint previousFee, uint newFee);
    event  MaxRequestsPerRequestorSet(uint8 previousMaxRequests, uint8 newMaxRequests);
    event  PairRegisterSet(address previousPairRegister, address newPairRegister);
    event  AntelopeBridgeEvmAddressSet(address previousAntelopeBridgeEvmAddress, address newAntelopeBridgeEvmAddress);

    uint public fee;
    uint8 public max_requests_per_requestor;

    address public antelope_bridge_evm_address;
    IPairBridgeRegister public pair_register;

    struct Request {
        uint id;
        address sender;
        uint256 tokenId;
        uint requested_at;
        string collectionName;
        string receiver;
    }

    Request[] public requests;

    struct Refund {
        uint id;
        uint256 tokenId;
        string antelope_token;
        string antelope_symbol;
        string receiver;
    }

    Refund[] public refunds;

    mapping(address => uint) public request_counts;
    uint request_id;
    uint refund_id;

    constructor(address _antelope_bridge_evm_address, IPairBridgeRegister _pair_register,  uint8 _max_requests_per_requestor, uint _fee) Ownable(msg.sender) {
        fee = _fee;
        pair_register = _pair_register;
        max_requests_per_requestor = _max_requests_per_requestor;
        antelope_bridge_evm_address = _antelope_bridge_evm_address;
        request_id = 1;
        refund_id = 1;
    }

    modifier onlyAntelopeBridge() {
        if(antelope_bridge_evm_address != msg.sender){
            revert Unauthorized();
        }
        _;
    }

    // SETTERS  ================================================================ >
    function setFee(uint _fee) external onlyOwner {
        uint previous = fee;
        fee = _fee;
        emit FeeSet(previous, _fee);
    }

    function setMaxRequestsPerRequestor(uint8 _max_requests_per_requestor) external onlyOwner {
        uint8 previous = max_requests_per_requestor;
        max_requests_per_requestor = _max_requests_per_requestor;
        emit MaxRequestsPerRequestorSet(previous, _max_requests_per_requestor);
    }

    function setPairRegister(IPairBridgeRegister _pair_register) external onlyOwner {
        address previous = address(pair_register);
        pair_register = _pair_register;
        emit PairRegisterSet(previous, address(_pair_register));
    }

    function setAntelopeBridgeEvmAddress(address _antelope_bridge_evm_address) external onlyOwner {
        address previous = antelope_bridge_evm_address;
        antelope_bridge_evm_address = _antelope_bridge_evm_address;
        emit AntelopeBridgeEvmAddressSet(previous, _antelope_bridge_evm_address);
    }

     // MAIN   ================================================================ >
     // SUCCESS ANTELOPE CALLBACK
     function requestSuccessful(uint id) external onlyAntelopeBridge {
        uint length = requests.length;
        for(uint i = 0; i < length; ++i){
            if(requests[i].id == id){
                emit BridgeToAntelopeSucceeded(id, requests[i].sender, requests[i].collectionName, requests[i].tokenId, requests[i].receiver);
                _removeRequest(i);
                break;
            }
        }
     }

     // REFUND ANTELOPE CALLBACK
     function refundSuccessful(uint id) external onlyAntelopeBridge {
        uint length = refunds.length;
        for(uint i = 0; i < length; ++i){
            if(refunds[i].id == id){
                refunds[i] = refunds[length - 1];
                emit BridgeFromAntelopeRefunded(id);
                refunds.pop();
                break;
            }
        }
     }

     function _removeRequest(uint i) internal {
        address sender = requests[i].sender;
        requests[i] = requests[requests.length - 1];
        requests.pop();
        --request_counts[sender];
     }

     function removeRequest(uint id) external onlyAntelopeBridge returns (bool) {
        uint length = requests.length;
        for(uint i = 0; i < length; ++i){
            if(requests[i].id == id){
                _removeRequest(i);
                return true;
            }
        }
        return false;
     }

     // FROM ANTELOPE BRIDGE NFT
     function bridgeTo(address token, address receiver, uint256 tokenId, uint256 cid, string calldata sender) external onlyAntelopeBridge {
        // Get pair & check it is not paused
        PairTypes.PairNFT memory pairData = pair_register.getPair(token);
        if(pairData.active == false){
            revert InactivePair();
        }

        try IQUDONFTToken(token).mint(receiver, tokenId, cid) {
            emit BridgeFromAntelopeSucceeded(receiver, token, tokenId);
        } catch {
            // Could not mint for whatever reason... Refund the Antelope tokens
            emit BridgeFromAntelopeFailed(receiver, token, tokenId, sender);
            refunds.push(Refund(refund_id, tokenId, pairData.collectionName, pairData.antelopeSymbolName, sender));
            ++refund_id;
        }
     }
     
     // BridgeNFT
     function bridge(IQUDONFTToken token, uint256 tokenId, string calldata receiver) external payable {
        // Checks
        if(msg.value != fee)
            revert IncorrectFee({received:msg.value, required:fee});

        if(request_counts[msg.sender] >= max_requests_per_requestor)
            revert MaxRequestorRequests();

        if(bytes(receiver).length < 1) // Minimum of 1 character
            revert ReceiverNameTooShort();
        if(bytes(receiver).length > 13) // Maximum of 13 character
            revert ReceiverNameTooLong();

        // Check token has bridge address
        if(token.bridge() != address(this))
            revert WrongBridge();

        if(tokenId == 0)
            revert InvalidTokenId(tokenId);

        // Check allowance is ok
        address approvedAddress = token.getApproved(tokenId);
        if(approvedAddress != address(this)) {
            revert TokenNotApproved(address(this));
        }

        // Check token is registered & active
        PairTypes.PairNFT memory pairData = pair_register.getPair(address(token));
        if(!pairData.active)
            revert PausedPair();

        // Create a request to be picked up and processed by the Antelope side
        requests.push(Request (request_id, msg.sender, tokenId, block.timestamp, pairData.collectionName, receiver));
        emit BridgeToAntelopeRequested(request_id, msg.sender, address(token), pairData.collectionName, tokenId, receiver);
        ++request_id;
        ++request_counts[msg.sender];

        // Send fee to the antelope bridge evm address (for the callback, removal of request, ...)
        payable(antelope_bridge_evm_address).transfer(msg.value);
        // Burn it <(;;)>
        try token.burn(tokenId){
            // Success
        } catch { // Burning failed... Nothing to do but revert...
            revert BurnFailed();
        }
     }
}