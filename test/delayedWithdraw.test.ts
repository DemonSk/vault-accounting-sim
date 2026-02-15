import { expect } from "chai";
import { ethers } from "hardhat";

describe("DelayedWithdraw", function () {
  async function deploy() {
    const [owner, alice] = await ethers.getSigners();

    const Token = await ethers.getContractFactory("MockToken");
    const token = await Token.deploy("mUSD", "mUSD", 6);

    const Accountant = await ethers.getContractFactory("RateAccountant");
    const accountant = await Accountant.deploy(owner.address, owner.address);
    await accountant.connect(owner).setMinDelay(0);
    await accountant.connect(owner).setMaxChangeBps(10_000);
    await accountant.connect(owner).setFees(0, 0);

    const Vault = await ethers.getContractFactory("Vault");
    const vault = await Vault.deploy(token.target, accountant.target);

    const DW = await ethers.getContractFactory("DelayedWithdraw");
    const dw = await DW.deploy(vault.target, 60); // 60s delay

    return { owner, alice, token, accountant, vault, dw };
  }

  it("queues and completes delayed withdraw", async () => {
    const { alice, token, vault, dw } = await deploy();

    await token.mint(alice.address, 1_000_000);
    await token.connect(alice).approve(vault.target, 1_000_000);
    await vault.connect(alice).deposit(1_000_000);

    await vault.connect(alice).approve(dw.target, 1_000_000);
    await dw.connect(alice).requestWithdraw(1_000_000);

    await ethers.provider.send("evm_increaseTime", [61]);
    await dw.connect(alice).completeWithdraw();

    const balance = await token.balanceOf(alice.address);
    expect(balance).to.equal(1_000_000);
  });
});
