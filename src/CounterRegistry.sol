// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title Counter Registry
/// @notice Monotonic counters keyed by bytes32 with admin bounds and batch views.
/// @dev Every write is monotonic. A zero key is rejected; a key starts at zero.
contract CounterRegistry {
    /// @notice Maximum number of keys accepted by one batch call.
    uint256 public constant MAX_BATCH = 128;
    /// @notice ABI version for off-chain clients.
    uint256 public constant ABI_VERSION = 1;

    /// @notice Current administrator.
    address public admin;
    /// @notice Pending administrator, or zero when no transfer is active.
    address public pendingAdmin;
    /// @notice When true, public increments are disabled.
    bool public paused;
    /// @notice Upper bound applied to every counter.
    uint256 public maxCounterValue;

    mapping(bytes32 => uint256) private _counters;
    mapping(bytes32 => uint256) private _updatedAt;
    /// @notice Number of keys that have ever been written with a non-zero value.
    uint256 public totalKeys;

    /// @notice Emitted when a counter is written.
    event CounterSet(
        bytes32 indexed key,
        uint256 previousValue,
        uint256 newValue,
        address indexed operator
    );
    /// @notice Emitted when an admin transfer is started.
    event AdminTransferStarted(address indexed currentAdmin, address indexed pendingAdmin);
    /// @notice Emitted when an admin transfer is accepted.
    event AdminTransferred(address indexed previousAdmin, address indexed newAdmin);
    /// @notice Emitted when maxCounterValue changes.
    event MaxCounterValueUpdated(uint256 previousMax, uint256 newMax);
    /// @notice Emitted when the public write path is paused.
    event Paused(address indexed operator);
    /// @notice Emitted when the public write path is unpaused.
    event Unpaused(address indexed operator);

    error NotAdmin(address caller);
    error ZeroAddress();
    error ZeroKey();
    error ZeroAmount();
    error PausedError();
    error BatchTooLarge(uint256 length, uint256 maximum);
    error CounterOverflow(bytes32 key, uint256 currentValue, uint256 amount);
    error ExceedsMax(uint256 proposedValue, uint256 maximum);
    error NonMonotonic(bytes32 key, uint256 currentValue, uint256 proposedValue);
    error NoPendingAdmin();
    error InvalidMax(uint256 proposedValue);

    modifier onlyAdmin() {
        if (msg.sender != admin) revert NotAdmin(msg.sender);
        _;
    }

    modifier whenNotPaused() {
        if (paused) revert PausedError();
        _;
    }

    /// @param initialAdmin Address that can set bounds, pause, and transfer admin.
    constructor(address initialAdmin) {
        if (initialAdmin == address(0)) revert ZeroAddress();
        admin = initialAdmin;
        maxCounterValue = type(uint256).max;
        emit AdminTransferred(address(0), initialAdmin);
    }

    /// @notice Increment a key by one.
    /// @param key Non-zero counter identifier.
    /// @return newValue Counter value after the increment.
    function set(bytes32 key) external whenNotPaused returns (uint256 newValue) {
        newValue = _increment(key, 1);
    }

    /// @notice Increment a key by a chosen amount.
    /// @param key Non-zero counter identifier.
    /// @param amount Positive increment.
    /// @return newValue Counter value after the increment.
    function bump(bytes32 key, uint256 amount) external whenNotPaused returns (uint256 newValue) {
        if (amount == 0) revert ZeroAmount();
        newValue = _increment(key, amount);
    }

    /// @notice Increment several keys by one each.
    /// @param keys Non-zero counter identifiers. Length must be at most MAX_BATCH.
    /// @return newValues Counter values after each increment.
    function setMany(bytes32[] calldata keys) external whenNotPaused returns (uint256[] memory newValues) {
        uint256 length = keys.length;
        if (length == 0) revert ZeroAmount();
        if (length > MAX_BATCH) revert BatchTooLarge(length, MAX_BATCH);
        newValues = new uint256[](length);
        for (uint256 i = 0; i < length; i++) {
            newValues[i] = _increment(keys[i], 1);
        }
    }

    /// @notice Set a key to a higher value. Only the admin can call this.
    /// @param key Non-zero counter identifier.
    /// @param value New value. Must be greater than the current value.
    /// @return The stored value.
    function setTo(bytes32 key, uint256 value) external onlyAdmin returns (uint256) {
        if (key == bytes32(0)) revert ZeroKey();
        if (value > maxCounterValue) revert ExceedsMax(value, maxCounterValue);
        uint256 current = _counters[key];
        if (value <= current) revert NonMonotonic(key, current, value);
        _writeCounter(key, current, value, msg.sender);
        return value;
    }

    /// @notice Read a counter.
    /// @param key Counter identifier.
    /// @return Current value, or zero if the key has never been written.
    function get(bytes32 key) external view returns (uint256) {
        return _counters[key];
    }

    /// @notice Read a counter and its last update block.
    /// @param key Counter identifier.
    /// @return value Current counter value.
    /// @return updatedAt Block number of the last write, or zero.
    function getWithMeta(bytes32 key) external view returns (uint256 value, uint256 updatedAt) {
        return (_counters[key], _updatedAt[key]);
    }

    /// @notice Read several counters in one call.
    /// @param keys Counter identifiers.
    /// @return values Current values in the same order as keys.
    function getMany(bytes32[] calldata keys) external view returns (uint256[] memory values) {
        uint256 length = keys.length;
        if (length > MAX_BATCH) revert BatchTooLarge(length, MAX_BATCH);
        values = new uint256[](length);
        for (uint256 i = 0; i < length; i++) {
            values[i] = _counters[keys[i]];
        }
    }

    /// @notice Update the upper bound for all counters.
    /// @param newMax New non-zero maximum.
    function setMaxCounterValue(uint256 newMax) external onlyAdmin {
        if (newMax == 0) revert InvalidMax(newMax);
        uint256 previous = maxCounterValue;
        maxCounterValue = newMax;
        emit MaxCounterValueUpdated(previous, newMax);
    }

    /// @notice Pause public increments.
    function pause() external onlyAdmin {
        if (paused) revert PausedError();
        paused = true;
        emit Paused(msg.sender);
    }

    /// @notice Resume public increments.
    function unpause() external onlyAdmin {
        if (!paused) revert PausedError();
        paused = false;
        emit Unpaused(msg.sender);
    }

    /// @notice Start a two-step admin transfer.
    /// @param nextAdmin Address that may accept the role.
    function beginAdminTransfer(address nextAdmin) external onlyAdmin {
        if (nextAdmin == address(0)) revert ZeroAddress();
        pendingAdmin = nextAdmin;
        emit AdminTransferStarted(admin, nextAdmin);
    }

    /// @notice Accept the admin role. Must be called by pendingAdmin.
    function acceptAdmin() external {
        if (msg.sender != pendingAdmin) revert NoPendingAdmin();
        address previous = admin;
        admin = pendingAdmin;
        pendingAdmin = address(0);
        emit AdminTransferred(previous, admin);
    }

    /// @notice Cancel a pending admin transfer.
    function cancelAdminTransfer() external onlyAdmin {
        if (pendingAdmin == address(0)) revert NoPendingAdmin();
        pendingAdmin = address(0);
        emit AdminTransferStarted(admin, address(0));
    }

    function _increment(bytes32 key, uint256 amount) internal returns (uint256 newValue) {
        if (key == bytes32(0)) revert ZeroKey();
        uint256 current = _counters[key];
        uint256 maximum = maxCounterValue;
        if (current > maximum) revert CounterOverflow(key, current, amount);
        if (amount > maximum - current) revert CounterOverflow(key, current, amount);
        newValue = current + amount;
        _writeCounter(key, current, newValue, msg.sender);
    }

    function _writeCounter(bytes32 key, uint256 previous, uint256 next, address operator) internal {
        if (previous == 0 && next > 0) {
            totalKeys += 1;
        }
        _counters[key] = next;
        _updatedAt[key] = block.number;
        emit CounterSet(key, previous, next, operator);
    }
}
