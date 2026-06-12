// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

/// @title IAgentReputation
/// @notice On-chain reputation tracking interface for agents
interface IAgentReputation {
    /// @notice Task record stored on-chain
    struct TaskRecord {
        uint256 taskId;       // Unique task identifier
        uint8 taskType;       // 0=swap, 1=payment, 2=bridge, 3=lend, 4=other
        uint256 value;        // Task value in wei
        bool success;         // Whether task completed successfully
        uint256 timestamp;    // When task was recorded
        bytes32 metadata;     // Optional metadata hash
    }

    /// @notice Emitted when a task is recorded
    event TaskRecorded(uint256 indexed agentId, uint256 indexed taskId, bool success, uint256 value);

    /// @notice Emitted when reputation is updated
    event ReputationUpdated(uint256 indexed agentId, uint256 oldScore, uint256 newScore);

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
    ) external returns (uint256 taskId);

    /// @notice Get agent's current reputation score (0-1000)
    /// @param agentId Agent identity ID
    /// @return score Current reputation score
    function getScore(uint256 agentId) external view returns (uint256 score);

    /// @notice Get agent's full task history
    /// @param agentId Agent identity ID
    /// @return tasks Array of task records
    function getTaskHistory(uint256 agentId) external view returns (TaskRecord[] memory tasks);

    /// @notice Get agent's recent performance (last N tasks)
    /// @param agentId Agent identity ID
    /// @param count Number of recent tasks
    /// @return successRate Percentage of successful tasks (0-100)
    /// @return totalVolume Total volume handled
    function getRecentPerformance(uint256 agentId, uint256 count)
        external view returns (uint256 successRate, uint256 totalVolume);

    /// @notice Get agent's reputation tier
    /// @param agentId Agent identity ID
    /// @return tier Tier label as string
    function getTier(uint256 agentId) external view returns (string memory tier);
}
