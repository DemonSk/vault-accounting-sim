// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.21;

contract RateAccountant {
    uint256 public constant BASE = 1e6; // 6-decimal rate
    uint256 public rate = BASE;

    address public updater;
    uint256 public lastUpdate;
    uint256 public minDelay = 20 hours;
    uint256 public maxChangeBps = 1500; // 15%

    event RateUpdated(uint256 oldRate, uint256 newRate);

    constructor(address _updater) {
        updater = _updater;
        lastUpdate = block.timestamp;
    }

    modifier onlyUpdater() {
        require(msg.sender == updater, "UPDATER");
        _;
    }

    function setUpdater(address _updater) external onlyUpdater {
        updater = _updater;
    }

    function setMinDelay(uint256 _minDelay) external onlyUpdater {
        minDelay = _minDelay;
    }

    function setMaxChangeBps(uint256 _bps) external onlyUpdater {
        maxChangeBps = _bps;
    }

    function updateRate(uint256 newRate) external onlyUpdater {
        require(block.timestamp >= lastUpdate + minDelay, "DELAY");
        require(newRate >= rate, "NO_DECREASE");
        uint256 maxRate = rate + ((rate * maxChangeBps) / 10000);
        require(newRate <= maxRate, "TOO_FAST");

        uint256 old = rate;
        rate = newRate;
        lastUpdate = block.timestamp;
        emit RateUpdated(old, newRate);
    }
}
