# Deployment checklist

## Before deploy

- [ ] solc version is 0.8.20 or newer
- [ ] `python3 scripts/compile_abi.py --solc solc --out build` succeeds
- [ ] ABI contains `set`, `bump`, `setMany`, `setTo`, `get`, `getWithMeta`, and `getMany`
- [ ] Constructor admin is a controlled address, not a burn address
- [ ] Initial `maxCounterValue` is intentional

## Deploy

- [ ] Deploy `CounterRegistry` with the admin address
- [ ] Record the deployed address and transaction hash
- [ ] Verify source with the exact compiler settings
- [ ] Confirm `maxCounterValue()` returns the expected ceiling

## After deploy

- [ ] Call `get(bytes32(0))` and confirm it returns zero
- [ ] Call `set` from an allowed account and read `get`
- [ ] Confirm `setTo` rejects a lower value
- [ ] Confirm `pause` blocks public writes
- [ ] Transfer admin through `beginAdminTransfer` and `acceptAdmin`

## Operational notes

- Keep the admin key separate from routine writer keys.
- Raise `maxCounterValue` before counters approach the current ceiling.
- Use `getMany` for dashboards instead of one call per key.
