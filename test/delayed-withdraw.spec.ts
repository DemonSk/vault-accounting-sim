import { expect } from "chai";
import { ethers } from "hardhat";

describe("DelayedWithdraw", () => {
  it("queues and completes withdraw after delay", async () => {
    const [owner, alice] = await ethers.getSigners();

    const Token = await ethers.getContractFactory("MockToken");
    const token = await Token.deploy("mUSD", "mUSD", 6);

    const Accountant = await ethers.getContractFactory("RateAccountant");
    const accountant = await Accountant.deploy(owner.address, owner.address);
    await accountant.connect(owner).setMinDelay(0);
    await accountant.connect(owner).setMaxChangeBps(10_000);

    const Vault = await ethers.getContractFactory("Vault");
    const vault = await Vault.deploy(token.target, accountant.target);

    const DW = await ethers.getContractFactory("DelayedWithdraw");
    const dw = await DW.deploy(vault.target, 3600); // 1h

    await token.mint(alice.address, 1_000_000);
    await token.connect(alice).approve(vault.target, 1_000_000);
    await vault.connect(alice).deposit(1_000_000);

    await vault.connect(alice).approve(dw.target, 1_000_000);
    await dw.connect(alice).requestWithdraw(1_000_000);

    await expect(dw.connect(alice).completeWithdraw()).to.be.revertedWith("TOO_EARLY");

    await ethers.provider.send("evm_increaseTime", [3600]);
    await dw.connect(alice).completeWithdraw();

    const bal = await token.balanceOf(alice.address);
    expect(bal).to.equal(1_000_000);
  });
});
