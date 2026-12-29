# pusd-deposit-wallet-exit

A Foundry script that exits a Polymarket Deposit Wallet without the relayer and delivers it as USDC.e.

## What it does

1. First run: calls `pause()` on the wallet, which starts the wallet factory's timelock.
2. Second run, after the delay: calls `withdrawERC20` to move pUSD to the owner, calls `unpause()`, approves the offramp, and unwraps pUSD to `DEST` as USDC.e.

All transactions are sent by the wallet owner. The script includes pUSD already held by the owner, so it can resume a partially completed exit.

## Requirements

- [Foundry](https://book.getfoundry.sh/)
- A Polymarket Deposit Wallet and its owner key
- POL for gas
- A Polygon RPC URL

## Setup

```shell
git clone --recurse-submodules https://github.com/cosmicsplendor/pusd-safe-unwrap
cd pusd-safe-unwrap
```

Create `.env` with the wallet, owner, destination, and RPC values:

```shell
# Copy from .env.example if a template is provided
# WALLET=0x0000000000000000000000000000000000000000
# OWNER=0x0000000000000000000000000000000000000000
# DEST=0x0000000000000000000000000000000000000000
# RPC=https://your-polygon-rpc.example
```

Do not put a private key or seed phrase in `.env`. Import the owner key into Foundry's encrypted keystore:

```shell
cast wallet import owner --interactive
```

### Verify the Deposit Wallet

Set `WALLET`, `OWNER`, `DEST`, and `RPC` in `.env`, then source it:

```shell
source .env
```

Check that the wallet owner is the EOA that will submit the transactions:

```shell
cast call "$WALLET" "owner()(address)" --rpc-url "$RPC"
```

The returned address must equal `$OWNER`.

Check the wallet's pause status:

```shell
cast call "$WALLET" "paused()(uint256)" --rpc-url "$RPC"
```

`0` means the wallet is not paused. A nonzero value is the Unix timestamp when it was paused.

Check the pUSD balance in the wallet:

```shell
cast call 0xC011a7E12a19f7B1f670d46F03B03f3342E82DFB \
  "balanceOf(address)(uint256)" "$WALLET" --rpc-url "$RPC"
```

The script also includes pUSD already held directly by `$OWNER`.

### Check POL for gas

The owner EOA must have enough native POL to pay Polygon gas:

```shell
cast balance "$OWNER" --rpc-url "$RPC"
cast gas-price --rpc-url "$RPC"
```

The balance is returned in wei, with 18 decimals. Keep a gas buffer for both runs and possible retries.

## Usage

Preview the behavior against a Polygon fork:

```shell
source .env

forge script script/WithdrawPUSD.sol:WithdrawPUSD \
  --fork-url "$RPC" --sender "$OWNER" -vvv
```

The fork simulation sends no transactions. For a real exit, run the script once to pause the wallet:

```shell
source .env

forge script script/WithdrawPUSD.sol:WithdrawPUSD \
  --rpc-url "$RPC" --sender "$OWNER" \
  --account owner --broadcast --slow \
  --gas-limit 2000000 \
  --gas-estimate-multiplier 300
```

`--gas-limit 2000000` provides enough gas to deploy and execute the Foundry script contract. `--gas-estimate-multiplier 300` sets each broadcast transaction's gas limit to 300% of Foundry's estimate, which prevents the wallet withdrawal from running out of gas.

Wait for the wallet factory's timelock, then run the same broadcast command again. The second run withdraws pUSD to the owner, unpauses the wallet, approves the offramp, and unwraps pUSD to `DEST`.

Do not run `pause()` again before the delay: it would restart the timelock.

## Contracts (Polygon, chain ID 137)

| Contract | Address |
|---|---|
| pUSD | `0xC011a7E12a19f7B1f670d46F03B03f3342E82DFB` |
| USDC.e | `0x2791Bca1f2de4661ED88A30C99A7a9449Aa84174` |
| CollateralOfframp | `0x2957922Eb93258b93368531d39fAcCA3B4dC5854` |

Verify every address against [Polymarket's documentation](https://docs.polymarket.com/resources/contracts) before use.

## Warnings

- Verify `DEST` yourself. The USDC.e transfer cannot be undone.
- Never put a private key or seed phrase in `.env`.
- `broadcast/` records addresses and transactions. Do not commit it.
- Once paused, the wallet cannot be unpaused until the timelock has passed.
- If a run stops partway, rerun it after accounting for the current state.
- This project is unaudited and unofficial, and is not affiliated with Polymarket. Use at your own risk.
