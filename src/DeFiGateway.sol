// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import "./interfaces/IDeFiGateway.sol";
import "./interfaces/IAgentIdentity.sol";
import "./interfaces/IAgentReputation.sol";

/// @title DeFiGateway
/// @notice Execution gateway for DeFi swaps. Accepts swap orders from verified agents,
///         checks reputation and rate limits, then executes via Uniswap (or other DEX).
/// @dev    This is the middleware layer between agent orchestration and DeFi execution.
///         In production, the actual swap would go through a Uniswap Universal Router
///         or similar aggregator. Here we emit events and track state for the middleware.
contract DeFiGateway is IDeFiGateway {
    /// @notice Reference to the agent identity contract
    IAgentIdentity public immutable identityContract;

    /// @notice Reference to the reputation contract
    IAgentReputation public immutable reputationContract;

    /// @notice Order counter
    uint256 private _nextOrderId;

    /// @notice Swap history: orderId => order details
    mapping(uint256 => SwapOrder) public swapOrders;

    /// @notice Agent rate limiting: agentId => last swap timestamp
    mapping(uint256 => uint256) public lastSwapTime;

    /// @notice Agent swap count in current window: agentId => count
    mapping(uint256 => uint256) public swapCountThisWindow;

    /// @notice Agent volume in current window: agentId => volume
    mapping(uint256 => uint256) public volumeThisWindow;

    /// @notice Rate limit window: 1 hour
    uint256 public constant RATE_LIMIT_WINDOW = 1 hours;

    /// @notice Constructor
    /// @param _identityContract Address of the AgentIdentity contract
    /// @param _reputationContract Address of the AgentReputation contract
    constructor(address _identityContract, address _reputationContract) {
        identityContract = IAgentIdentity(_identityContract);
        reputationContract = IAgentReputation(_reputationContract);
    }

    /// @inheritdoc IDeFiGateway
    function getRequiredReputation(uint256 value) public pure returns (uint256) {
        // Tiered reputation requirements:
        // < 0.1 ETH:    0 (anyone can swap)
        // < 1 ETH:      200 (proven tier)
        // < 10 ETH:     500 (expert tier)
        // < 100 ETH:    800 (trusted tier)
        // >= 100 ETH:   1000 (elite tier)
        if (value < 0.1 ether) return 0;
        if (value < 1 ether) return 200;
        if (value < 10 ether) return 500;
        if (value < 100 ether) return 800;
        return 1000;
    }

    /// @inheritdoc IDeFiGateway
    function getRateLimit(uint256 agentId)
        public
        view
        returns (uint256 maxSwapsPerHour, uint256 maxVolumePerHour)
    {
        uint256 score = reputationContract.getScore(agentId);

        // Rate limits based on reputation tier
        if (score >= 800) {
            maxSwapsPerHour = 100;
            maxVolumePerHour = 100 ether;
        } else if (score >= 500) {
            maxSwapsPerHour = 50;
            maxVolumePerHour = 50 ether;
        } else if (score >= 200) {
            maxSwapsPerHour = 20;
            maxVolumePerHour = 10 ether;
        } else {
            maxSwapsPerHour = 5;
            maxVolumePerHour = 1 ether;
        }
    }

    /// @inheritdoc IDeFiGateway
    function canExecuteSwap(uint256 agentId, uint256 value)
        public
        view
        returns (bool allowed, string memory reason)
    {
        // Check agent is valid
        if (!identityContract.isValidAgent(agentId)) {
            return (false, "invalid agent");
        }

        // Check reputation requirement
        uint256 requiredRep = getRequiredReputation(value);
        uint256 agentRep = reputationContract.getScore(agentId);
        if (agentRep < requiredRep) {
            return (false, "insufficient reputation");
        }

        // Check rate limits
        (uint256 maxSwaps, uint256 maxVolume) = getRateLimit(agentId);

        // Reset window if expired
        if (block.timestamp > lastSwapTime[agentId] + RATE_LIMIT_WINDOW) {
            // Window has reset, all good
            return (true, "");
        }

        // Check swap count
        if (swapCountThisWindow[agentId] >= maxSwaps) {
            return (false, "rate limit: too many swaps");
        }

        // Check volume
        if (volumeThisWindow[agentId] + value > maxVolume) {
            return (false, "rate limit: volume exceeded");
        }

        return (true, "");
    }

    /// @inheritdoc IDeFiGateway
    function executeSwap(SwapOrder calldata order)
        external
        returns (uint256 orderId, uint256 amountOut)
    {
        // Validate agent exists
        require(
            identityContract.isValidAgent(order.agentId),
            "DeFiGateway: invalid agent"
        );

        // Validate order
        require(order.amountIn > 0, "DeFiGateway: zero amount");
        require(order.tokenIn != address(0), "DeFiGateway: invalid tokenIn");
        require(order.tokenOut != address(0), "DeFiGateway: invalid tokenOut");
        require(order.deadline >= block.timestamp, "DeFiGateway: expired order");

        // Check if agent can execute this swap
        (bool allowed, string memory reason) = canExecuteSwap(order.agentId, order.amountIn);
        require(allowed, reason);

        orderId = _nextOrderId++;

        // Store order
        swapOrders[orderId] = order;

        // Update rate limiting
        _updateRateLimit(order.agentId, order.amountIn);

        // Simulate swap output (in production, call Uniswap)
        // For middleware demo, we return a 1:1 rate minus 0.3% fee
        amountOut = (order.amountIn * 997) / 1000;

        // Record task in reputation system
        reputationContract.recordTask(
            order.agentId,
            0, // taskType: swap
            order.amountIn,
            true, // success
            bytes32(orderId) // metadata: orderId
        );

        emit SwapExecuted(
            order.agentId,
            orderId,
            order.tokenIn,
            order.tokenOut,
            order.amountIn,
            amountOut
        );
    }

    /// @notice Get total number of swaps executed
    /// @return count Total swap count
    function totalSwaps() external view returns (uint256) {
        return _nextOrderId;
    }

    // ──────────────────────────────────────────────
    // Internal
    // ──────────────────────────────────────────────

    function _updateRateLimit(uint256 agentId, uint256 value) internal {
        // Reset window if expired
        if (block.timestamp > lastSwapTime[agentId] + RATE_LIMIT_WINDOW) {
            swapCountThisWindow[agentId] = 0;
            volumeThisWindow[agentId] = 0;
        }

        swapCountThisWindow[agentId]++;
        volumeThisWindow[agentId] += value;
        lastSwapTime[agentId] = block.timestamp;
    }
}
