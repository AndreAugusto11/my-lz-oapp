// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

error Unauthorized();
error OnlyOwnerOrRequestor();
error InactivePair();
error PausedPair();
error IncorrectFee(uint received, uint required);
error AmountTooLow(uint received, uint required);
error AmountTooHigh(uint max);
error InvalidPairedDecimals();
error MaxRequestorRequests();
error MaxRequests();
error ReceiverNameTooShort();
error ReceiverNameTooLong();
error WrongBridge();
error AllowanceTooLow(uint256 allowance, uint256 required);
error BurnFailed();

error PairNotFound();
error PairTokenRegisted();
error PairTokenPending();
error NotTokenOwner();
error NotERC20();
error NotERC721();
error AntelopeAlreadyPaired();
error BadAntelopeSymbol();
error BadAntelopeAccount();
error RequestNotFound();
error RequestNotAntelopeSigned();
error InvalidTokenId(uint256 tokenId);
error TokenNotApproved(address required);
