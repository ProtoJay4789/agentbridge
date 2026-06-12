// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import "forge-std/Test.sol";
import "../src/AgentIdentity.sol";

contract AgentIdentityTest is Test {
    AgentIdentity public identity;
    address public owner;
    address public operator;
    address public stranger;

    function setUp() public {
        owner = address(this);
        operator = address(0x1);
        stranger = address(0x2);
        identity = new AgentIdentity();
    }

    function test_mintAgent() public {
        string[] memory caps = new string[](2);
        caps[0] = "swap";
        caps[1] = "lend";

        uint256 agentId = identity.mintAgent("TestAgent", caps);

        assertEq(agentId, 0, "First agent should have ID 0");
        assertTrue(identity.isValidAgent(0), "Agent should be valid");
        assertEq(identity.totalAgents(), 1, "Total should be 1");
    }

    function test_mintAgent_storesData() public {
        string[] memory caps = new string[](1);
        caps[0] = "swap";

        uint256 agentId = identity.mintAgent("SwapBot", caps);
        IAgentIdentity.AgentData memory agent = identity.getAgent(agentId);

        assertEq(agent.name, "SwapBot");
        assertEq(agent.owner, owner);
        assertTrue(agent.active);
    }

    function test_mintAgent_capabilities() public {
        string[] memory caps = new string[](3);
        caps[0] = "swap";
        caps[1] = "bridge";
        caps[2] = "lend";

        uint256 agentId = identity.mintAgent("MultiAgent", caps);
        string[] memory result = identity.getCapabilities(agentId);

        assertEq(result.length, 3);
        assertEq(result[0], "swap");
        assertEq(result[1], "bridge");
        assertEq(result[2], "lend");
    }

    function test_mintAgent_revertEmptyName() public {
        string[] memory caps = new string[](1);
        caps[0] = "swap";

        vm.expectRevert("AgentIdentity: name required");
        identity.mintAgent("", caps);
    }

    function test_mintAgent_revertEmptyCapabilities() public {
        string[] memory caps = new string[](0);

        vm.expectRevert("AgentIdentity: at least one capability required");
        identity.mintAgent("Agent", caps);
    }

    function test_mintAgent_revertNonOwner() public {
        string[] memory caps = new string[](1);
        caps[0] = "swap";

        vm.prank(stranger);
        vm.expectRevert(abi.encodeWithSignature("OwnableUnauthorizedAccount(address)", stranger));
        identity.mintAgent("Agent", caps);
    }

    function test_isAgentOwner() public {
        string[] memory caps = new string[](1);
        caps[0] = "swap";

        uint256 agentId = identity.mintAgent("Agent", caps);

        assertTrue(identity.isAgentOwner(agentId, owner));
        assertFalse(identity.isAgentOwner(agentId, stranger));
    }

    function test_isValidAgent_invalidId() public {
        assertFalse(identity.isValidAgent(999));
    }

    function test_deactivateAgent() public {
        string[] memory caps = new string[](1);
        caps[0] = "swap";

        uint256 agentId = identity.mintAgent("Agent", caps);
        assertTrue(identity.isValidAgent(agentId));

        identity.deactivateAgent(agentId);
        assertFalse(identity.isValidAgent(agentId));
    }

    function test_deactivateAgent_revertNonOwner() public {
        string[] memory caps = new string[](1);
        caps[0] = "swap";

        uint256 agentId = identity.mintAgent("Agent", caps);

        vm.prank(stranger);
        vm.expectRevert("AgentIdentity: not authorized");
        identity.deactivateAgent(agentId);
    }

    function test_deactivateAgent_revertAlreadyInactive() public {
        string[] memory caps = new string[](1);
        caps[0] = "swap";

        uint256 agentId = identity.mintAgent("Agent", caps);
        identity.deactivateAgent(agentId);

        vm.expectRevert("AgentIdentity: already inactive");
        identity.deactivateAgent(agentId);
    }

    function test_updateCapabilities() public {
        string[] memory caps = new string[](1);
        caps[0] = "swap";

        uint256 agentId = identity.mintAgent("Agent", caps);

        string[] memory newCaps = new string[](2);
        newCaps[0] = "swap";
        newCaps[1] = "bridge";

        identity.updateCapabilities(agentId, newCaps);

        string[] memory result = identity.getCapabilities(agentId);
        assertEq(result.length, 2);
        assertEq(result[1], "bridge");
    }

    function test_updateCapabilities_revertEmptyCapabilities() public {
        string[] memory caps = new string[](1);
        caps[0] = "swap";

        uint256 agentId = identity.mintAgent("Agent", caps);

        string[] memory emptyCaps = new string[](0);
        vm.expectRevert("AgentIdentity: at least one capability required");
        identity.updateCapabilities(agentId, emptyCaps);
    }

    function test_multipleAgents() public {
        string[] memory caps = new string[](1);
        caps[0] = "swap";

        uint256 id1 = identity.mintAgent("Agent1", caps);
        uint256 id2 = identity.mintAgent("Agent2", caps);

        assertEq(id1, 0);
        assertEq(id2, 1);
        assertEq(identity.totalAgents(), 2);
    }

    function test_totalAgents() public {
        assertEq(identity.totalAgents(), 0);

        string[] memory caps = new string[](1);
        caps[0] = "swap";

        identity.mintAgent("Agent1", caps);
        identity.mintAgent("Agent2", caps);
        identity.mintAgent("Agent3", caps);

        assertEq(identity.totalAgents(), 3);
    }
}
