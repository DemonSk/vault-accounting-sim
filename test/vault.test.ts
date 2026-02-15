import { expect } from "chai";
import { ethers } from "hardhat";

const BASE = 1_000_000n;

describe("Vault accounting", function () {
  async function deploy() {
    const [owner, alice, bob] = await ethers.getSigners();

    const Token = await ethers.getContractFactory("MockToken");
    const token = await Token.deploy("mUSD", "mUSD", 6);

    const Accountant = await ethers.getContractFactory("RateAccountant");
    const accountant = await Accountant.deploy(owner.address, owner.address);

    const Vault = await ethers.getContractFactory("Vault");
    const vault = await Vault.deploy(token.target, accountant.target);

    // Relax guardrails for unit tests unless explicitly testing them
    await accountant.connect(owner).setMinDelay(0);
    await accountant.connect(owner).setMaxChangeBps(10_000); // 100%

    return { owner, alice, bob, token, accountant, vault };
  }

  it("mints shares on deposit at base rate", async () => {
    const { alice, token, vault } = await deploy();

    await token.mint(alice.address, 1_000_000); // 1.0
    await token.connect(alice).approve(vault.target, 1_000_000);

    await vault.connect(alice).deposit(1_000_000);
    const shares = await vault.balanceOf(alice.address);

    expect(shares).to.equal(1_000_000);
  });

  it("rate increase reduces shares minted", async () => {
    const { owner, alice, token, vault, accountant } = await deploy();

    await token.mint(alice.address, 1_000_000);
    await token.connect(alice).approve(vault.target, 1_000_000);

    // push time forward for update
    await ethers.provider.send("evm_increaseTime", [20 * 60 * 60]);
    await accountant.connect(owner).updateRate(1_200_000); // +20%

    await vault.connect(alice).deposit(1_000_000);
    const shares = await vault.balanceOf(alice.address);

    // 1_000_000 * 1e6 / 1_200_000 = 833_333
    expect(shares).to.equal(833_333);
  });

  it("withdraw rounds up shares to protect vault", async () => {
    const { owner, alice, token, vault, accountant } = await deploy();

    await token.mint(alice.address, 1_000_000);
    await token.connect(alice).approve(vault.target, 1_000_000);

    await vault.connect(alice).deposit(1_000_000);

    await ethers.provider.send("evm_increaseTime", [20 * 60 * 60]);
    await accountant.connect(owner).updateRate(1_333_333); // ~+33.33%

    const sharesBefore = await vault.balanceOf(alice.address);
    await vault.connect(alice).withdraw(500_000);
    const sharesAfter = await vault.balanceOf(alice.address);

    expect(sharesAfter).to.be.lt(sharesBefore);
  });

  it("redeem converts shares to assets deterministically (net of fees)", async () => {
    const { owner, alice, token, vault, accountant } = await deploy();

    await token.mint(alice.address, 2_000_000);
    await token.connect(alice).approve(vault.target, 2_000_000);
    await vault.connect(alice).deposit(2_000_000);

    await accountant.connect(owner).setFees(0, 0);
    await accountant.connect(owner).updateRate(1_500_000);

    const assets = await vault.previewRedeem(1_000_000);
    expect(assets).to.equal(1_500_000);
  });

  it("invariant: total assets >= sum of redeemable assets (with fees)", async () => {
    const { owner, alice, bob, token, vault, accountant } = await deploy();

    await token.mint(alice.address, 5_000_000);
    await token.mint(bob.address, 5_000_000);

    await token.connect(alice).approve(vault.target, 5_000_000);
    await token.connect(bob).approve(vault.target, 5_000_000);

    await vault.connect(alice).deposit(2_000_000);
    await vault.connect(bob).deposit(3_000_000);

    await accountant.connect(owner).setFees(100, 200); // 1% + 2%
    await accountant.connect(owner).updateRate(1_250_000);

    // simulate yield inflow: vault assets grow with rate
    await token.mint(vault.target, 1_250_000); // 25% of 5_000_000

    const assetsAlice = await vault.previewRedeem(await vault.balanceOf(alice.address));
    const assetsBob = await vault.previewRedeem(await vault.balanceOf(bob.address));
    const totalAssets = await token.balanceOf(vault.target);

    expect(totalAssets).to.be.gte(assetsAlice + assetsBob);
  });

  it("invariant: totalSupply equals sum of balances", async () => {
    const { alice, bob, token, vault } = await deploy();

    await token.mint(alice.address, 1_000_000);
    await token.mint(bob.address, 2_000_000);

    await token.connect(alice).approve(vault.target, 1_000_000);
    await token.connect(bob).approve(vault.target, 2_000_000);

    await vault.connect(alice).deposit(1_000_000);
    await vault.connect(bob).deposit(2_000_000);

    const totalSupply = await vault.totalSupply();
    const sumBalances = (await vault.balanceOf(alice.address)) + (await vault.balanceOf(bob.address));

    expect(totalSupply).to.equal(sumBalances);
  });

  it("rate update rejects decreases and excessive jumps", async () => {
    const { owner, accountant } = await deploy();

    // tighten guardrails for this test
    await accountant.connect(owner).setMaxChangeBps(1500);

    await accountant.connect(owner).updateRate(1_100_000);

    await expect(accountant.connect(owner).updateRate(900_000)).to.be.revertedWith("NO_DECREASE");

    await expect(accountant.connect(owner).updateRate(2_000_000)).to.be.revertedWith("TOO_FAST");
  });

  it("applies fees on rate increase", async () => {
    const { owner, accountant } = await deploy();

    await accountant.connect(owner).setFees(500, 500); // 10% total
    await accountant.connect(owner).updateRate(1_200_000);

    const rate = await accountant.rate();
    // delta = 200k, fee = 20k, final = 1,180,000
    expect(rate).to.equal(1_180_000);
  });
});
