# pusd-safe-unwrap

A Foundry project for moving the whole pUSD balance of a 1-of-1 Safe on Polygon to a chosen address as USDC.e.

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
git clone --recurse-submodules https://github.com/cosmicsplendor/pusd-safe-unwrap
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

### Finding the Safe that holds the pUSD

The address Polymarket shows may not be the contract that currently holds the pUSD. Set the candidate contract in `.env` as `SAFE` after identifying the funded address:

```shell
# The Safe contract that currently holds the pUSD
# (it may differ from the address Polymarket shows)
SAFE=0x0000000000000000000000000000000000000000
```

Test each candidate address by checking the pUSD `balanceOf`:

```shell
source .env

cast call 0xC011a7E12a19f7B1f670d46F03B03f3342E82DFB \
  "balanceOf(address)(uint256)" <ADDRESS> --rpc-url "$RPC"
```

For the address with a nonzero balance, verify that it is a 1-of-1 Safe owned by you:

```shell
cast call <ADDRESS> "getOwners()(address[])" --rpc-url "$RPC"
cast call <ADDRESS> "getThreshold()(uint256)" --rpc-url "$RPC"
```

- If your EOA is listed and the threshold is `1`, set `SAFE` to that address and continue.
- If those calls revert, the funded address is not a Safe. It could be another kind of Polymarket wallet, such as a proxy or deposit wallet, and this script will not work on it.
- If your own EOA holds the pUSD, no Safe script is needed; use `approve` and `unwrap` directly.

### Checking POL for gas

The address that initiates and signs the transactions must hold enough native POL on Polygon to pay gas. If the Safe is owned by your EOA, check that EOA:

```shell
source .env

cast balance "$OWNER" --rpc-url "$RPC"
```

If `OWNER` is not already set in `.env`, replace `"$OWNER"` with the EOA address that will submit the transactions. The address shown may be `0.0`; verify the balance is enough for both `execTransaction` calls and leave a small buffer.

```shell
source .env

cast gas-price --rpc-url "$RPC"
```

The above checks current polygon gas price

## Usage

```shell
source .env

# Forked simulation: reads live Polygon state and simulates both Safe calls
# without broadcasting transactions
forge script script/WithdrawPUSD.sol:WithdrawPUSD \
  --fork-url "$RPC" --sender "$OWNER" -vvv

# Broadcast
forge script script/WithdrawPUSD.sol:WithdrawPUSD --rpc-url "$RPC" --sender "$OWNER" \
  --account owner --broadcast --slow
```

The forked simulation requires no private key or broadcast. It proves only that the script succeeds against the current fork state; it does not prove an address, contract, or allowance outside this repository is safe.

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
