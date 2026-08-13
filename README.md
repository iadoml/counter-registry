# counter-registry

Monotonic counter registry for bytes32 keys. Each key moves forward only, with an admin-set ceiling and overflow checks on every write.

Public writes use `set(key)` or `bump(key, amount)`. Reads use `get(key)` and `getMany(keys)`.

```sh
python3 scripts/compile_abi.py --solc solc --out build
```

Source: https://github.com/iadoml/counter-registry
