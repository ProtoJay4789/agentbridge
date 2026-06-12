// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

/// @title IAgentIdentity
/// @notice ERC-8004 agent identity interface
interface IAgentIdentity {
    /// @notice Agent data stored on-chain
    struct AgentData {
        string name;           // Human-readable agent name
        address owner;         // Agent operator address
        uint256 createdAt;     // Creation timestamp
        string[] capabilities; // Agent capabilities (e.g., "swap", "lend", "bridge")
        bool active;           // Whether agent is still active
    }

    /// @notice Emitted when a new agent identity is minted
    event AgentMinted(uint256 indexed agentId, address indexed owner, string name);

    /// @notice Emitted when an agent's capabilities are updated
    event CapabilitiesUpdated(uint256 indexed agentId, string[] capabilities);

    /// @notice Emitted when an agent is deactivated
    event AgentDeactivated(uint256 indexed agentId);

    /// @notice Mint a new agent identity NFT
    /// @param name Human-readable agent name
    /// @param capabilities Agent capabilities
    /// @return agentId The new agent's token ID
    function mintAgent(string calldata name, string[] calldata capabilities) external returns (uint256 agentId);

    /// @notice Get agent data by ID
    /// @param agentId Agent token ID
    /// @return Agent data struct
    function getAgent(uint256 agentId) external view returns (AgentData memory);

    /// @notice Get agent capabilities
    /// @param agentId Agent token ID
    /// @return capabilities Array of capability strings
    function getCapabilities(uint256 agentId) external view returns (string[] memory);

    /// @notice Check if an agent ID is valid and active
    /// @param agentId Agent token ID
    /// @return True if agent exists and is active
    function isValidAgent(uint256 agentId) external view returns (bool);

    /// @notice Check if an address owns a specific agent
    /// @param agentId Agent token ID
    /// @param addr Address to check
    /// @return True if addr is the owner
    function isAgentOwner(uint256 agentId, address addr) external view returns (bool);

    /// @notice Deactivate an agent
    /// @param agentId Agent token ID
    function deactivateAgent(uint256 agentId) external;

    /// @notice Total number of agents minted
    /// @return count Total agent count
    function totalAgents() external view returns (uint256 count);
}
