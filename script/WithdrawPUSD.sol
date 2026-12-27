// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Script, console2} from "forge-std/Script.sol";

interface IDepositWallet {
    function owner() external view returns (address);
    function factory() external view returns (address);
    function paused() external view returns (uint256);
    function pause() external;
    function unpause() external;
    function withdrawERC20(address token, address to, uint256 amount) external;
}

interface IDepositWalletFactory {
    function timelockDelay() external view returns (uint256);
}

interface IERC20 {
    function balanceOf(address account) external view returns (uint256);
    function approve(address spender, uint256 amount) external returns (bool);
}

interface ICollateralOfframp {
    function unwrap(address asset, address to, uint256 amount) external;
}

/// Exits a Polymarket Deposit Wallet without the relayer. Run it twice:
///   run 1: pauses the wallet, which starts the timelock
///   run 2: after the delay, pUSD goes to OWNER, then to DEST as USDC.e
contract WithdrawPUSD is Script {
    // https://docs.polymarket.com/resources/contracts
    address constant PUSD    = 0xC011a7E12a19f7B1f670d46F03B03f3342E82DFB;
    address constant USDCE   = 0x2791Bca1f2de4661ED88A30C99A7a9449Aa84174;
    address constant OFFRAMP = 0x2957922Eb93258b93368531d39fAcCA3B4dC5854;

    function run() external {
        IDepositWallet wallet = IDepositWallet(vm.envAddress("WALLET"));
        address owner = vm.envAddress("OWNER");
        address dest = vm.envAddress("DEST");

        require(block.chainid == 137, "not Polygon");
        require(address(wallet).code.length > 0, "WALLET has no code");
        require(wallet.owner() == owner, "OWNER does not own WALLET");
        require(dest != address(0) && dest != address(wallet), "bad DEST");

        uint256 inWallet = IERC20(PUSD).balanceOf(address(wallet));
        uint256 pausedAt = wallet.paused();

        if (inWallet > 0) {
            uint256 delay = IDepositWalletFactory(wallet.factory()).timelockDelay();

            if (pausedAt == 0) {
                console2.log("Pausing. Timelock in seconds:", delay);
                vm.startBroadcast(owner);
                wallet.pause();
                vm.stopBroadcast();
                console2.log("Run again after the timelock has passed.");
                return;
            }
            // Never pause again: that would restart the timelock
            if (block.timestamp <= pausedAt + delay) {
                console2.log("Still locked. Seconds left:", pausedAt + delay - block.timestamp + 1);
                return;
            }
        }

        // Includes pUSD the owner already held, so a half-finished run can resume
        uint256 amount = inWallet + IERC20(PUSD).balanceOf(owner);
        require(amount > 0, "no pUSD to withdraw");
        console2.log("pUSD to unwrap (6 decimals):", amount);
        console2.log("Recipient:", dest);

        vm.startBroadcast(owner);
        if (inWallet > 0) {
            wallet.withdrawERC20(PUSD, owner, inWallet);
            wallet.unpause();
        }
        IERC20(PUSD).approve(OFFRAMP, amount);
        ICollateralOfframp(OFFRAMP).unwrap(USDCE, dest, amount);
        vm.stopBroadcast();
    }
}