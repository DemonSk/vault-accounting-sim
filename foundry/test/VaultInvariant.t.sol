// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.21;

import "forge-std/Test.sol";
import "contracts/MockToken.sol";
import "contracts/RateAccountant.sol";
import "contracts/Vault.sol";

contract VaultInvariant is Test {
    MockToken token;
    RateAccountant accountant;
    Vault vault;

    function setUp() public {
        token = new MockToken("mUSD", "mUSD", 6);
        accountant = new RateAccountant(address(this), address(this));
        accountant.setMinDelay(0);
        accountant.setMaxChangeBps(10_000);
        vault = new Vault(address(token), address(accountant));

        token.mint(address(this), 10_000_000);
        token.approve(address(vault), type(uint256).max);
    }

    function testFuzz_depositWithdrawInvariant(uint256 depositAmt, uint256 withdrawAmt) public {
        depositAmt = bound(depositAmt, 1, 1_000_000);
        withdrawAmt = bound(withdrawAmt, 1, depositAmt);

        vault.deposit(depositAmt);
        vault.withdraw(withdrawAmt);

        uint256 assets = token.balanceOf(address(vault));
        uint256 redeemable = vault.previewRedeem(vault.balanceOf(address(this)));
        assertGe(assets, redeemable);
    }

    function testFuzz_rateIncreaseNoDecrease(uint256 newRate) public {
        newRate = bound(newRate, 1_000_000, 2_000_000);
        accountant.updateRate(newRate);
        assertGe(accountant.rate(), 1_000_000);
    }
}
