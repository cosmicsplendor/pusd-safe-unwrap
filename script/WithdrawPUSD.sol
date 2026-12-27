// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Script, console2} from "forge-std/Script.sol";

interface ISafe {
    function isOwner(address owner) external view returns (bool);
    function getThreshold() external view returns (uint256);
    function execTransaction(
        address to, uint256 value, bytes calldata data, uint8 operation,
        uint256 safeTxGas, uint256 baseGas, uint256 gasPrice,
        address gasToken, address payable refundReceiver, bytes memory signatures
    ) external payable returns (bool success);
}

interface IERC20 {
    function balanceOf(address account) external view returns (uint256);
    function approve(address spender, uint256 amount) external returns (bool);
}

interface ICollateralOfframp {
    function unwrap(address asset, address to, uint256 amount) external;
}

/// Moves the Safe's whole pUSD balance to DEST as USDC.e, in two transactions.
contract WithdrawPUSD is Script {
    // Loaded from the environment in run()
    address internal SAFE;
    address internal OWNER;
    address internal DEST;

    // https://docs.polymarket.com/resources/contracts
    address constant PUSD    = 0xC011a7E12a19f7B1f670d46F03B03f3342E82DFB;
    address constant USDCE   = 0x2791Bca1f2de4661ED88A30C99A7a9449Aa84174;
    address constant OFFRAMP = 0x2957922Eb93258b93368531d39fAcCA3B4dC5854;

    function run() external {
        SAFE = vm.envAddress("SAFE");
        OWNER = vm.envAddress("OWNER");
        DEST = vm.envAddress("DEST");
        require(DEST != address(0) && DEST != SAFE, "bad DEST");

        // Preflight: fail here, before spending gas, if any assumption is wrong
        require(block.chainid == 137, "not Polygon");
        require(SAFE.code.length > 0, "SAFE has no code");
        require(ISafe(SAFE).isOwner(OWNER), "OWNER is not a Safe owner");
        require(ISafe(SAFE).getThreshold() == 1, "Safe needs more than 1 signature");

        uint256 amount = IERC20(PUSD).balanceOf(SAFE);
        require(amount > 0, "Safe holds no pUSD");
        uint256 destBefore = IERC20(USDCE).balanceOf(DEST);

        console2.log("pUSD to withdraw (6 decimals):", amount);
        console2.log("Recipient:", DEST);

        vm.startBroadcast(OWNER);
        // Tx 1: the Safe lets the offramp pull exactly this amount
        _exec(PUSD, abi.encodeCall(IERC20.approve, (OFFRAMP, amount)));
        // Tx 2: the offramp takes the pUSD and sends USDC.e to DEST
        _exec(OFFRAMP, abi.encodeCall(ICollateralOfframp.unwrap, (USDCE, DEST, amount)));
        vm.stopBroadcast();

        require(IERC20(PUSD).balanceOf(SAFE) == 0, "pUSD still in Safe");
        require(IERC20(USDCE).balanceOf(DEST) == destBefore + amount, "DEST not paid");
        console2.log("Simulation OK");
    }

    function _exec(address to, bytes memory data) internal {
        // Pre-validated signature: r = owner, s = 0, v = 1 (65 bytes).
        // Valid only because OWNER is also msg.sender.
        bytes memory sig = abi.encodePacked(uint256(uint160(OWNER)), uint256(0), uint8(1));
        bool ok = ISafe(SAFE).execTransaction(
            to, 0, data, 0, 0, 0, 0, address(0), payable(address(0)), sig
        );
        require(ok, "Safe tx failed");
    }
}