// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

/// @title IDeFiGateway
/// @notice DeFi execution gateway interface
interface IDeFiGateway {
    /// @notice Swap order structure
    struct SwapOrder {
        uint256 agentId;       // Agent executing the swap
        address tokenIn;       // Input token address
        address tokenOut;      // Output token address
        uint256 amountIn;      // Input amount
        uint256 minAmountOut;  // Minimum output (slippage protection)
        uint256 deadline;      // Transaction deadline
        bytes extraData;       // Optional extra data for DEX routing
    }

    /// @notice Emitted when a swap is executed
    event SwapExecuted(
        uint256 indexed agentId,
        uint256 indexed orderId,
        address tokenIn,
        address tokenOut,
        uint256 amountIn,
        uint256 amountOut
    );

    /// @notice Emitted when a swap is rejected
    event SwapRejected(uint256 indexed agentId, uint256 indexed orderId, string reason);

    /// @notice Execute a swap through the gateway
    /// @param order Swap order details
    /// @return orderId The order identifier
    /// @return amountOut Actual output amount
    function executeSwap(SwapOrder calldata order)
        external returns (uint256 orderId, uint256 amountOut);

    /// @notice Get minimum reputation required for a given swap value
    /// @param value Swap value in wei
    /// @return minReputation Minimum reputation score required
    function getRequiredReputation(uint256 value) external view returns (uint256 minReputation);

    /// @notice Get rate limit for an agent based on their tier
    /// @param agentId Agent identity ID
    /// @return maxSwapsPerHour Maximum swaps allowed per hour
    /// @return maxVolumePerHour Maximum volume per hour in wei
    function getRateLimit(uint256 agentId)
        external view returns (uint256 maxSwapsPerHour, uint256 maxVolumePerHour);

    /// @notice Check if an agent can execute a swap right now
    /// @param agentId Agent identity ID
    /// @param value Swap value in wei
    /// @return allowed True if swap is allowed
    /// @return reason Reason string if not allowed
    function canExecuteSwap(uint256 agentId, uint256 value)
        external view returns (bool allowed, string memory reason);
}
