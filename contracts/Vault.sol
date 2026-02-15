// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.21;

import "./MockToken.sol";
import "./RateAccountant.sol";

contract Vault {
    MockToken public immutable asset;
    RateAccountant public immutable accountant;

    string public name = "Vault Share";
    string public symbol = "vSHARE";
    uint8 public immutable decimals = 6;

    uint256 public totalSupply;
    mapping(address => uint256) public balanceOf;
    mapping(address => mapping(address => uint256)) public allowance;

    event Deposit(address indexed user, uint256 assets, uint256 shares);
    event Withdraw(address indexed user, uint256 assets, uint256 shares);
    event Approval(address indexed owner, address indexed spender, uint256 value);
    event Transfer(address indexed from, address indexed to, uint256 value);

    constructor(address _asset, address _accountant) {
        asset = MockToken(_asset);
        accountant = RateAccountant(_accountant);
    }

    function previewDeposit(uint256 assets) public view returns (uint256 shares) {
        uint256 rate = accountant.rate();
        // shares = assets * BASE / rate
        shares = (assets * accountant.BASE()) / rate;
    }

    function previewWithdraw(uint256 assets) public view returns (uint256 shares) {
        uint256 rate = accountant.rate();
        shares = (assets * accountant.BASE() + rate - 1) / rate; // round up
    }

    function previewRedeem(uint256 shares) public view returns (uint256 assets) {
        uint256 rate = accountant.rate();
        // assets = shares * rate / BASE
        assets = (shares * rate) / accountant.BASE();
    }

    function approve(address spender, uint256 amount) external returns (bool) {
        allowance[msg.sender][spender] = amount;
        emit Approval(msg.sender, spender, amount);
        return true;
    }

    function transfer(address to, uint256 amount) external returns (bool) {
        _transfer(msg.sender, to, amount);
        return true;
    }

    function transferFrom(address from, address to, uint256 amount) external returns (bool) {
        uint256 allowed = allowance[from][msg.sender];
        require(allowed >= amount, "ALLOWANCE");
        allowance[from][msg.sender] = allowed - amount;
        _transfer(from, to, amount);
        return true;
    }

    function _transfer(address from, address to, uint256 amount) internal {
        require(balanceOf[from] >= amount, "BALANCE");
        balanceOf[from] -= amount;
        balanceOf[to] += amount;
        emit Transfer(from, to, amount);
    }

    // duplicate _transfer removed

    function deposit(uint256 assets) external returns (uint256 shares) {
        require(assets > 0, "ZERO");
        shares = previewDeposit(assets);
        require(shares > 0, "ZERO_SHARES");

        asset.transferFrom(msg.sender, address(this), assets);
        totalSupply += shares;
        balanceOf[msg.sender] += shares;

        emit Deposit(msg.sender, assets, shares);
    }

    function withdraw(uint256 assets) external returns (uint256 shares) {
        require(assets > 0, "ZERO");
        shares = previewWithdraw(assets);
        require(balanceOf[msg.sender] >= shares, "SHARES");

        balanceOf[msg.sender] -= shares;
        totalSupply -= shares;
        asset.transfer(msg.sender, assets);

        emit Withdraw(msg.sender, assets, shares);
    }

    function redeem(uint256 shares) external returns (uint256 assets) {
        require(shares > 0, "ZERO");
        require(balanceOf[msg.sender] >= shares, "SHARES");
        assets = previewRedeem(shares);
        require(assets > 0, "ZERO_ASSETS");

        balanceOf[msg.sender] -= shares;
        totalSupply -= shares;
        asset.transfer(msg.sender, assets);

        emit Withdraw(msg.sender, assets, shares);
    }
}
