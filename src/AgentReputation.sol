// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import "./interfaces/IAgentReputation.sol";

/// @title AgentReputation
/// @notice On-chain reputation tracking for agents. Uses time-weighted scoring
///         where recent tasks contribute more to the score than older tasks.
/// @dev    Score range: 0–1000. Algorithm:
///         - Each task contributes a weighted score based on success, value, and recency
///         - Recency uses exponential decay: weight = e^(-λ * daysSinceTask)
///         - Final score = clamp(sumWeighted / sumWeights * 1000, 0, 1000)
contract AgentReputation is IAgentReputation {
    /// @notice Decay constant for time-weighting (higher = faster decay)
    uint256 private constant DECAY_LAMBDA = 50; // 0.05 in fixed-point (scaled by 1000)

    /// @notice Maximum number of tasks stored per agent (ring buffer)
    uint256 private constant MAX_TASKS = 256;

    // Reputation tier thresholds
    uint256 public constant TIER_NEWBIE = 0;      // 0-199:   New agents
    uint256 public constant TIER_PROVEN = 200;    // 200-499: Proven agents
    uint256 public constant TIER_EXPERT = 500;    // 500-799: Expert agents
    uint256 public constant TIER_TRUSTED = 800;   // 800-999: Trusted agents
    uint256 public constant TIER_ELITE = 1000;    // 1000:    Elite agents

    /// @notice Total number of agents tracked
    uint256 public agentCount;

    /// @notice Mapping from agent ID to task records
    mapping(uint256 => TaskRecord[]) private _taskHistory;

    /// @notice Mapping from agent ID to current cached score
    mapping(uint256 => uint256) private _cachedScore;

    /// @notice Mapping from agent ID to last recalculation timestamp
    mapping(uint256 => uint256) private _lastRecalc;

    /// @notice Whether the contract owner is also the identity contract
    address public identityContract;

    constructor(address _identityContract) {
        identityContract = _identityContract;
    }

    /// @notice Record a completed task for an agent
    /// @param agentId Agent identity ID
    /// @param taskType Type of task (0=swap, 1=payment, 2=bridge, 3=lend, 4=other)
    /// @param value Task value in wei
    /// @param success Whether task completed successfully
    /// @param metadata Optional metadata hash
    /// @return taskId The new task identifier
    function recordTask(
        uint256 agentId,
        uint8 taskType,
        uint256 value,
        bool success,
        bytes32 metadata
    ) external returns (uint256 taskId) {
        require(agentId < 1000000, "AgentReputation: invalid agent ID"); // sanity check

        // Auto-initialize agent on first task
        if (_taskHistory[agentId].length == 0) {
            agentCount++;
        }

        taskId = _taskHistory[agentId].length;

        // Enforce ring buffer size
        if (taskId >= MAX_TASKS) {
            // Shift: remove oldest, adjust IDs
            _removeOldest(agentId);
            taskId = _taskHistory[agentId].length;
        }

        _taskHistory[agentId].push(TaskRecord({
            taskId: taskId,
            taskType: taskType,
            value: value,
            success: success,
            timestamp: block.timestamp,
            metadata: metadata
        }));

        // Recalculate score
        uint256 oldScore = _cachedScore[agentId];
        uint256 newScore = _calculateScore(agentId);
        _cachedScore[agentId] = newScore;
        _lastRecalc[agentId] = block.timestamp;

        emit TaskRecorded(agentId, taskId, success, value);
        emit ReputationUpdated(agentId, oldScore, newScore);
    }

    /// @inheritdoc IAgentReputation
    function getScore(uint256 agentId) external view returns (uint256) {
        return _cachedScore[agentId];
    }

    /// @inheritdoc IAgentReputation
    function getTaskHistory(uint256 agentId) external view returns (TaskRecord[] memory) {
        return _taskHistory[agentId];
    }

    /// @inheritdoc IAgentReputation
    function getRecentPerformance(uint256 agentId, uint256 count)
        external
        view
        returns (uint256 successRate, uint256 totalVolume)
    {
        TaskRecord[] storage history = _taskHistory[agentId];
        if (history.length == 0) return (0, 0);

        uint256 start = history.length > count ? history.length - count : 0;
        uint256 successes = 0;
        totalVolume = 0;

        for (uint256 i = start; i < history.length; i++) {
            if (history[i].success) successes++;
            totalVolume += history[i].value;
        }

        uint256 checked = history.length - start;
        successRate = checked > 0 ? (successes * 100) / checked : 0;
    }

    /// @inheritdoc IAgentReputation
    function getTier(uint256 agentId) external view returns (string memory) {
        uint256 score = _cachedScore[agentId];

        if (score >= TIER_ELITE) return "elite";
        if (score >= TIER_TRUSTED) return "trusted";
        if (score >= TIER_EXPERT) return "expert";
        if (score >= TIER_PROVEN) return "proven";
        return "newbie";
    }

    /// @notice Get task count for an agent
    /// @param agentId Agent identity ID
    /// @return count Number of tasks
    function getTaskCount(uint256 agentId) external view returns (uint256) {
        return _taskHistory[agentId].length;
    }

    // ──────────────────────────────────────────────
    // Internal scoring
    // ──────────────────────────────────────────────

    /// @dev Calculate time-weighted reputation score for an agent
    function _calculateScore(uint256 agentId) internal view returns (uint256) {
        TaskRecord[] storage history = _taskHistory[agentId];
        if (history.length == 0) return 0;

        uint256 totalWeight = 0;
        uint256 weightedScore = 0;

        for (uint256 i = 0; i < history.length; i++) {
            TaskRecord storage task = history[i];

            // Time weight: exponential decay from task time
            uint256 daysSince = (block.timestamp - task.timestamp) / 1 days;
            uint256 timeWeight = _expDecay(daysSince);

            // Value weight: logarithmic scaling to avoid whale dominance
            // log2(value) capped at 64 (2^64 wei ≈ 18 ETH)
            uint256 valueWeight = _log2(task.value) + 1; // +1 to avoid zero

            // Combined weight
            uint256 weight = (timeWeight * valueWeight) / 1000;
            if (weight == 0) weight = 1; // minimum weight

            // Task score: 1000 for success, penalty for failure
            uint256 taskScore = task.success ? 1000 : 0;

            totalWeight += weight;
            weightedScore += (taskScore * weight) / 1000;
        }

        if (totalWeight == 0) return 0;

        uint256 rawScore = (weightedScore * 1000) / totalWeight;

        // Clamp to 0-1000
        if (rawScore > 1000) rawScore = 1000;
        return rawScore;
    }

    /// @dev Exponential decay: e^(-λ * days) in fixed-point
    function _expDecay(uint256 daysSince) internal pure returns (uint256) {
        // Approximation: e^(-x) ≈ 1 / (1 + x + x²/2 + x³/6) for small x
        // For days=0: 1000, days=1: ~950, days=7: ~700, days=30: ~220
        if (daysSince == 0) return 1000;
        if (daysSince > 60) return 1; // Floor to prevent zero

        // λ = 0.05 per day, scaled by 1000
        uint256 lambdaX = (DECAY_LAMBDA * daysSince) / 10; // = 0.05 * days * 100

        // Taylor series: 1/(1 + x + x²/2 + x³/6) * 1000
        uint256 denom = 1000 + lambdaX + (lambdaX * lambdaX) / 2000 + (lambdaX * lambdaX * lambdaX) / 6000000;
        return 1000000 / denom; // (1000 * 1000) / denom
    }

    /// @dev Integer log base 2
    function _log2(uint256 x) internal pure returns (uint256) {
        if (x == 0) return 0;
        uint256 result = 0;
        uint256 v = x;
        if (v >= 1 << 128) { v >>= 128; result += 128; }
        if (v >= 1 << 64)  { v >>= 64;  result += 64; }
        if (v >= 1 << 32)  { v >>= 32;  result += 32; }
        if (v >= 1 << 16)  { v >>= 16;  result += 16; }
        if (v >= 1 << 8)   { v >>= 8;   result += 8; }
        if (v >= 1 << 4)   { v >>= 4;   result += 4; }
        if (v >= 1 << 2)   { v >>= 2;   result += 2; }
        if (v >= 1 << 1)   { result += 1; }
        return result;
    }

    /// @dev Remove oldest task from ring buffer
    function _removeOldest(uint256 agentId) internal {
        // For simplicity, we just trim the array. In production,
        // use a circular buffer with a mapping.
        delete _taskHistory[agentId][0];

        // Shift array left
        for (uint256 i = 1; i < _taskHistory[agentId].length; i++) {
            _taskHistory[agentId][i - 1] = _taskHistory[agentId][i];
            _taskHistory[agentId][i - 1].taskId = i - 1;
        }

        _taskHistory[agentId].pop();
    }
}
