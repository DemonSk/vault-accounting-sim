// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.21;

contract RateAccountant {
    uint256 public constant BASE = 1e6; // 6-decimal rate
    uint256 public rate = BASE;

    address public updater;
    address public feeRecipient;
    uint256 public lastUpdate;
    uint256 public minDelay = 20 hours;
    uint256 public maxChangeBps = 1500; // 15%

    // fees in basis points (bps)
    uint256 public platformFeeBps = 0;     // on all yield
    uint256 public performanceFeeBps = 0;  // on positive yield

    event RateUpdated(uint256 oldRate, uint256 newRate, uint256 feeBpsApplied);

    constructor(address _updater, address _feeRecipient) {
        updater = _updater;
        feeRecipient = _feeRecipient;
        lastUpdate = block.timestamp;
    }

    modifier onlyUpdater() {
        require(msg.sender == updater, "UPDATER");
        _;
    }

    function setUpdater(address _updater) external onlyUpdater {
        updater = _updater;
    }

    function setFeeRecipient(address _recipient) external onlyUpdater {
        feeRecipient = _recipient;
    }

    function setMinDelay(uint256 _minDelay) external onlyUpdater {
        minDelay = _minDelay;
    }

    function setMaxChangeBps(uint256 _bps) external onlyUpdater {
        maxChangeBps = _bps;
    }

    function setFees(uint256 _platformFeeBps, uint256 _performanceFeeBps) external onlyUpdater {
        require(_platformFeeBps <= 2000, "PLATFORM_FEE_HIGH");
        require(_performanceFeeBps <= 2000, "PERF_FEE_HIGH");
        platformFeeBps = _platformFeeBps;
        performanceFeeBps = _performanceFeeBps;
    }

    function updateRate(uint256 newRate) external onlyUpdater {
        require(block.timestamp >= lastUpdate + minDelay, "DELAY");
        require(newRate >= rate, "NO_DECREASE");
        uint256 maxRate = rate + ((rate * maxChangeBps) / 10000);
        require(newRate <= maxRate, "TOO_FAST");

        uint256 old = rate;
        uint256 feeBpsApplied = 0;

        if (newRate > old) {
            uint256 delta = newRate - old;
            uint256 feeBps = platformFeeBps + performanceFeeBps;
            if (feeBps > 0) {
                uint256 fee = (delta * feeBps) / 10000;
                newRate = newRate - fee;
                feeBpsApplied = feeBps;
            }
        }

        rate = newRate;
        lastUpdate = block.timestamp;
        emit RateUpdated(old, newRate, feeBpsApplied);
    }
}
