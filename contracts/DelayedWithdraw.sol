// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.21;

import "./Vault.sol";

/// @notice Simple delayed withdraw queue (demo)
contract DelayedWithdraw {
    Vault public immutable vault;
    uint256 public immutable delay;

    struct Request {
        uint256 shares;
        uint256 readyAt;
    }

    mapping(address => Request) public requests;

    event Requested(address indexed user, uint256 shares, uint256 readyAt);
    event Completed(address indexed user, uint256 shares, uint256 assets);

    constructor(Vault _vault, uint256 _delay) {
        vault = _vault;
        delay = _delay;
    }

    function requestWithdraw(uint256 shares) external {
        require(shares > 0, "ZERO");
        // move shares into this contract
        vault.transferFrom(msg.sender, address(this), shares);
        requests[msg.sender] = Request({shares: shares, readyAt: block.timestamp + delay});
        emit Requested(msg.sender, shares, block.timestamp + delay);
    }

    function completeWithdraw() external returns (uint256 assets) {
        Request memory req = requests[msg.sender];
        require(req.shares > 0, "NO_REQ");
        require(block.timestamp >= req.readyAt, "TOO_EARLY");
        delete requests[msg.sender];

        assets = vault.redeem(req.shares);
        // transfer assets from this contract to user
        vault.asset().transfer(msg.sender, assets);
        emit Completed(msg.sender, req.shares, assets);
    }
}
