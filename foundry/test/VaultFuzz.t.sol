// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.21;

import "forge-std/Test.sol";
import "contracts/MockToken.sol";
import "contracts/RateAccountant.sol";
import "contracts/Vault.sol";

contract VaultFuzzTest is Test {
    MockToken token;
    RateAccountant accountant;
    Vault vault;

    function setUp() public {
        token = new MockToken("mUSD", "mUSD", 6);
        accountant = new RateAccountant(address(this), address(this));
        vault = new Vault(address(token), address(accountant));

        accountant.setMinDelay(0);
        accountant.setMaxChangeBps(10000);
        accountant.setFees(0, 0);
    }

    function testFuzz_depositRedeem_roundTrip(uint96 assets) public {
        vm.assume(assets > 0);
        token.mint(address(this), assets);
        token.approve(address(vault), assets);

        uint256 shares = vault.deposit(assets);
        uint256 redeemed = vault.redeem(shares);

        // round-trip should not create assets
        assertLe(redeemed, assets);
    }
}
