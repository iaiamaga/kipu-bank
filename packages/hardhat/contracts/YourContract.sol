//SPDX-License-Identifier: MIT
pragma solidity >=0.8.0 <0.9.0;

/**
 * @title KipuBank
 * @author KipuBank Team
 * @notice A secure smart contract that allows users to deposit and withdraw native tokens (ETH)
 *         into personal vaults with deposit and withdrawal limits
 * @dev Implements security best practices including custom errors, checks-effects-interactions pattern,
 *      and safe native token transfers
 */
contract KipuBank {
    // ============ Custom Errors ============

    /// @notice Thrown when a deposit would exceed the global bank capacity
    error DepositExceedsBankCap(uint256 depositAmount, uint256 availableCapacity);

    /// @notice Thrown when a withdrawal amount exceeds the maximum allowed per transaction
    error WithdrawalExceedsLimit(uint256 withdrawalAmount, uint256 maxWithdrawal);

    /// @notice Thrown when a user attempts to withdraw more than their vault balance
    error InsufficientVaultBalance(uint256 requestedAmount, uint256 availableBalance);

    /// @notice Thrown when a deposit amount is zero
    error ZeroDepositAmount();

    /// @notice Thrown when a withdrawal amount is zero
    error ZeroWithdrawalAmount();

    /// @notice Thrown when a native token transfer fails
    error TransferFailed(address recipient, uint256 amount);

    /// @notice Thrown when bankCap is set to zero in constructor
    error InvalidBankCap();

    /// @notice Thrown when maxWithdrawalPerTx is set to zero in constructor
    error InvalidMaxWithdrawalPerTx();

    // ============ State Variables ============

    /// @notice Maximum total amount of ETH that can be deposited across all vaults
    uint256 public immutable bankCap;

    /// @notice Maximum amount of ETH that can be withdrawn per transaction
    uint256 public immutable maxWithdrawalPerTx;

    /// @notice Mapping of user addresses to their personal vault balances
    mapping(address => uint256) public vaults;

    /// @notice Total number of successful deposits made to the contract
    uint256 public totalDeposits;

    /// @notice Total number of successful withdrawals made from the contract
    uint256 public totalWithdrawals;

    /// @notice Total amount of ETH deposited across all vaults (for tracking against bankCap)
    uint256 public totalDeposited;

    // ============ Events ============

    /// @notice Emitted when a user successfully deposits ETH into their vault
    /// @param user The address of the user making the deposit
    /// @param amount The amount of ETH deposited
    /// @param newBalance The user's vault balance after the deposit
    event Deposit(address indexed user, uint256 amount, uint256 newBalance);

    /// @notice Emitted when a user successfully withdraws ETH from their vault
    /// @param user The address of the user making the withdrawal
    /// @param amount The amount of ETH withdrawn
    /// @param newBalance The user's vault balance after the withdrawal
    event Withdrawal(address indexed user, uint256 amount, uint256 newBalance);

    // ============ Constructor ============

    /// @notice Initializes the KipuBank contract with deposit and withdrawal limits
    /// @param _bankCap Maximum total amount of ETH that can be deposited across all vaults
    /// @param _maxWithdrawalPerTx Maximum amount of ETH that can be withdrawn per transaction
    /// @dev Both parameters must be greater than zero
    constructor(uint256 _bankCap, uint256 _maxWithdrawalPerTx) {
        if (_bankCap == 0) revert InvalidBankCap();
        if (_maxWithdrawalPerTx == 0) revert InvalidMaxWithdrawalPerTx();

        bankCap = _bankCap;
        maxWithdrawalPerTx = _maxWithdrawalPerTx;
    }

    // ============ External Functions ============

    /// @notice Allows users to deposit native tokens (ETH) into their personal vault
    /// @dev Follows checks-effects-interactions pattern for security
    /// @dev Emits Deposit event on success
    function deposit() external payable {
        // Checks: Validate deposit amount
        if (msg.value == 0) {
            revert ZeroDepositAmount();
        }

        // Checks: Validate deposit doesn't exceed bank capacity
        _checkDepositLimit(msg.value);

        // Effects: Update state variables
        vaults[msg.sender] += msg.value;
        totalDeposits += 1;
        totalDeposited += msg.value;

        // Interactions: Emit event
        emit Deposit(msg.sender, msg.value, vaults[msg.sender]);
    }

    /// @notice Allows users to withdraw funds from their personal vault
    /// @param _amount The amount of ETH to withdraw from the user's vault
    /// @dev Follows checks-effects-interactions pattern for security
    /// @dev Emits Withdrawal event on success
    function withdraw(uint256 _amount) external {
        // Checks: Validate withdrawal amount
        if (_amount == 0) {
            revert ZeroWithdrawalAmount();
        }

        // Checks: Validate withdrawal doesn't exceed per-transaction limit
        _checkWithdrawalLimit(_amount);

        // Checks: Validate user has sufficient balance
        uint256 userBalance = vaults[msg.sender];
        if (_amount > userBalance) {
            revert InsufficientVaultBalance(_amount, userBalance);
        }

        // Effects: Update state variables before external call
        vaults[msg.sender] -= _amount;
        totalWithdrawals += 1;
        totalDeposited -= _amount;

        // Interactions: Transfer ETH to user
        (bool success, ) = payable(msg.sender).call{value: _amount}("");
        if (!success) {
            revert TransferFailed(msg.sender, _amount);
        }

        // Interactions: Emit event
        emit Withdrawal(msg.sender, _amount, vaults[msg.sender]);
    }

    // ============ View Functions ============

    /// @notice Returns the vault balance for a given user address
    /// @param _user The address of the user to query
    /// @return The balance of the user's vault in wei
    function getVaultBalance(address _user) external view returns (uint256) {
        return vaults[_user];
    }

    /// @notice Returns the available capacity for new deposits
    /// @return The amount of ETH that can still be deposited before reaching bankCap
    function getAvailableCapacity() external view returns (uint256) {
        if (totalDeposited >= bankCap) {
            return 0;
        }
        return bankCap - totalDeposited;
    }

    // ============ Private Functions ============

    /// @notice Internal function to check if a deposit would exceed the bank capacity
    /// @param _depositAmount The amount of ETH being deposited
    /// @dev Reverts with DepositExceedsBankCap error if limit would be exceeded
    function _checkDepositLimit(uint256 _depositAmount) private view {
        uint256 newTotal = totalDeposited + _depositAmount;
        if (newTotal > bankCap) {
            revert DepositExceedsBankCap(_depositAmount, bankCap - totalDeposited);
        }
    }

    /// @notice Internal function to check if a withdrawal exceeds the per-transaction limit
    /// @param _withdrawalAmount The amount of ETH being withdrawn
    /// @dev Reverts with WithdrawalExceedsLimit error if limit would be exceeded
    function _checkWithdrawalLimit(uint256 _withdrawalAmount) private view {
        if (_withdrawalAmount > maxWithdrawalPerTx) {
            revert WithdrawalExceedsLimit(_withdrawalAmount, maxWithdrawalPerTx);
        }
    }

    // ============ Receive Function ============

    /// @notice Allows the contract to receive ETH directly
    /// @dev This function is intentionally empty - users should use deposit() instead
    receive() external payable {
        // Direct ETH transfers are not automatically deposited
        // Users must call deposit() to add funds to their vault
    }
}
