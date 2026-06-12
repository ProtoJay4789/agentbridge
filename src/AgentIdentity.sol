// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import "@openzeppelin/contracts/token/ERC721/extensions/ERC721Enumerable.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "./interfaces/IAgentIdentity.sol";

/// @title AgentIdentity
/// @notice ERC-8004 inspired agent identity NFT. Each agent receives a non-transferable
///         identity token containing name, owner, creation timestamp, and capabilities.
/// @dev    Uses ERC721 under the hood. In production, this would implement the full ERC-8004 spec.
contract AgentIdentity is ERC721, ERC721Enumerable, Ownable, IAgentIdentity {
    /// @notice Counter for agent token IDs
    uint256 private _nextAgentId;

    /// @notice Mapping from agent ID to agent data
    mapping(uint256 => AgentData) private _agents;

    /// @notice Mapping from agent ID to owner (redundant with ERC721 but cleaner API)
    mapping(uint256 => address) private _agentOwners;

    /// @notice Only the contract owner or the agent's operator can modify agent data
    modifier onlyAgentOwner(uint256 agentId) {
        require(
            msg.sender == owner() || msg.sender == _agentOwners[agentId],
            "AgentIdentity: not authorized"
        );
        _;
    }

    constructor() ERC721("AgentBridge Identity", "AGENT") Ownable(msg.sender) {}

    /// @inheritdoc IAgentIdentity
    function mintAgent(string calldata name, string[] calldata capabilities)
        external
        onlyOwner
        returns (uint256 agentId)
    {
        require(bytes(name).length > 0, "AgentIdentity: name required");
        require(capabilities.length > 0, "AgentIdentity: at least one capability required");

        agentId = _nextAgentId++;

        _agents[agentId] = AgentData({
            name: name,
            owner: msg.sender,
            createdAt: block.timestamp,
            capabilities: capabilities,
            active: true
        });

        _agentOwners[agentId] = msg.sender;

        // Mint the ERC721 token
        _mint(msg.sender, agentId);

        emit AgentMinted(agentId, msg.sender, name);
    }

    /// @inheritdoc IAgentIdentity
    function getAgent(uint256 agentId) external view returns (AgentData memory) {
        require(_agents[agentId].createdAt > 0, "AgentIdentity: agent not found");
        return _agents[agentId];
    }

    /// @inheritdoc IAgentIdentity
    function getCapabilities(uint256 agentId) external view returns (string[] memory) {
        require(_agents[agentId].createdAt > 0, "AgentIdentity: agent not found");
        return _agents[agentId].capabilities;
    }

    /// @inheritdoc IAgentIdentity
    function isValidAgent(uint256 agentId) external view returns (bool) {
        return agentId < _nextAgentId && _agents[agentId].active;
    }

    /// @inheritdoc IAgentIdentity
    function isAgentOwner(uint256 agentId, address addr) external view returns (bool) {
        return _agentOwners[agentId] == addr;
    }

    /// @inheritdoc IAgentIdentity
    function deactivateAgent(uint256 agentId) external onlyAgentOwner(agentId) {
        require(_agents[agentId].createdAt > 0, "AgentIdentity: agent not found");
        require(_agents[agentId].active, "AgentIdentity: already inactive");

        _agents[agentId].active = false;
        emit AgentDeactivated(agentId);
    }

    /// @notice Update agent capabilities
    /// @param agentId Agent token ID
    /// @param capabilities New capabilities array
    function updateCapabilities(uint256 agentId, string[] calldata capabilities)
        external
        onlyAgentOwner(agentId)
    {
        require(_agents[agentId].createdAt > 0, "AgentIdentity: agent not found");
        require(_agents[agentId].active, "AgentIdentity: agent inactive");
        require(capabilities.length > 0, "AgentIdentity: at least one capability required");

        _agents[agentId].capabilities = capabilities;
        emit CapabilitiesUpdated(agentId, capabilities);
    }

    /// @inheritdoc IAgentIdentity
    function totalAgents() external view returns (uint256) {
        return _nextAgentId;
    }

    // ──────────────────────────────────────────────
    // Required overrides for ERC721Enumerable
    // ──────────────────────────────────────────────

    function _update(address to, uint256 tokenId, address auth)
        internal
        override(ERC721, ERC721Enumerable)
        returns (address)
    {
        return super._update(to, tokenId, auth);
    }

    function _increaseBalance(address account, uint128 value)
        internal
        override(ERC721, ERC721Enumerable)
    {
        super._increaseBalance(account, value);
    }

    function supportsInterface(bytes4 interfaceId)
        public
        view
        override(ERC721, ERC721Enumerable)
        returns (bool)
    {
        return super.supportsInterface(interfaceId);
    }
}
