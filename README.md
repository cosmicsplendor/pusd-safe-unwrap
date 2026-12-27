# pusd-safe-unwrap

A Foundry project for moving the whole pUSD balance of a 1-of-1 Safe on Polygon to a chosen address as USDC.e.

> **Status:** Work in progress. The Safe withdrawal script is not implemented yet.

## What it will do

1. `approve`: let Polymarket's CollateralOfframp spend the Safe's pUSD.
2. `unwrap`: let the offramp take the pUSD and send USDC.e to `DEST`.

Both transactions will go through `execTransaction` using the Safe owner. The script will run in dry-run mode unless broadcast mode is explicitly enabled.

## Requirements

- [Foundry](https://book.getfoundry.sh/)
- A Safe with threshold 1 that holds pUSD
- The owner's key and POL for gas
- A Polygon RPC URL

## Setup

```shell
git clone --recurse-submodules <this-repo-url>
cd pusd-safe-unwrap
```

Before running the script, copy the example environment file once it is provided:

```shell
cp .env.example .env
```

Fill in the Safe, destination, RPC, and sender addresses. Do not put a private key in `.env`.

You can import the owner key into Foundry's encrypted keystore:

```shell
cast wallet import owner --interactive
```

## Planned usage

```shell
source .env

# Dry run: sends no transactions
forge script script/WithdrawPUSD.s.sol --rpc-url "$RPC" --sender "$OWNER"

# Broadcast
forge script script/WithdrawPUSD.s.sol --rpc-url "$RPC" --sender "$OWNER" \
  --account owner --broadcast --slow
```

The commands above describe the intended interface and may not work until `script/WithdrawPUSD.s.sol` and `.env.example` are implemented.

## Contracts (Polygon, chain ID 137)

| Contract | Address |
|---|---|
| pUSD | `0xC011a7E12a19f7B1f670d46F03B03f3342E82DFB` |
| USDC.e | `0x2791Bca1f2de4661ED88A30C99A7a9449Aa84174` |
| CollateralOfframp | `0x2957922Eb93258b93368531d39fAcCA3B4dC5854` |

Verify every address against [Polymarket's documentation](https://docs.polymarket.com/resources/contracts) before use.

## Warnings

- Verify `DEST` yourself. The transfer cannot be undone.
- Never put a private key or seed phrase in `.env`.
- `broadcast/` records addresses and transactions. Do not commit it.
- If the unwrap transaction fails after approval succeeds, the approval remains in place. Re-running the script may need to account for the existing allowance.
- This project is unaudited and unofficial, and is not affiliated with Polymarket or Safe. Use at your own risk.
