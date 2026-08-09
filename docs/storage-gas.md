# Storage and gas notes

## Storage layout

| Slot | Field | Type | Notes |
| --- | --- | --- | --- |
| 0 | admin | address | 20 bytes |
| 1 | pendingAdmin | address | zero when idle |
| 2 | paused | bool | public write gate |
| 3 | maxCounterValue | uint256 | ceiling for every key |
| 4 | _counters | mapping | key to current value |
| 5 | _updatedAt | mapping | key to last write block |
| 6 | totalKeys | uint256 | keys written at least once |

The compiler packs `admin`, `pendingAdmin`, and `paused` into one slot when possible. The two mappings each occupy one slot and their values live at keccak256(key . slot).

## Write path

`set(key)` and `bump(key, amount)` share `_increment`. The checks are ordered to fail before any storage write:

1. reject `bytes32(0)`
2. read the current value
3. reject when `current > maxCounterValue`
4. reject when `amount > maxCounterValue - current`
5. write the new value and update the block number

The subtraction check covers both the admin ceiling and uint256 overflow. With the default ceiling of `type(uint256).max`, a counter at the maximum value rejects every further increment.

## Gas notes

- A first write to a key pays a cold SSTORE and adds one to `totalKeys`.
- Later writes pay a warm SSTORE and skip the `totalKeys` branch.
- `getMany` and `setMany` cap input at `MAX_BATCH` (128) to keep loops bounded.
- View calls do not consume gas from the caller when used through `eth_call`.
- `setTo` is admin-only and intended for repair or migration, not routine traffic.

## Invariants

- A key value never decreases.
- A key value never exceeds `maxCounterValue`.
- `totalKeys` counts keys that moved from zero to a non-zero value.
- `_updatedAt[key]` is zero until the first write.
