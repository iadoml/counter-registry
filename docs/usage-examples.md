# Usage examples

Increment a key by one:

```solidity
registry.set(bytes32('orders-2024'));
```

Increment by a custom amount:

```solidity
registry.bump(bytes32('orders-2024'), 5);
```

Read a single value:

```solidity
uint256 current = registry.get(bytes32('orders-2024'));
```

Read several values at once:

```solidity
bytes32[] memory keys = new bytes32[](2);
keys[0] = bytes32('orders-2024');
keys[1] = bytes32('refunds-2024');
uint256[] memory values = registry.getMany(keys);
```

Admin repair writes must move forward and stay under `maxCounterValue`.
