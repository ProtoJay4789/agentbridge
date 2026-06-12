// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import "forge-std/Test.sol";
import "../src/AgentReputation.sol";

contract AgentReputationTest is Test {
    AgentReputation public reputation;
    uint256 constant AGENT_ID = 1;

    function setUp() public {
        reputation = new AgentReputation(address(0));
    }

    function test_recordTask_initializesAgent() public {
        assertEq(reputation.agentCount(), 0);

        reputation.recordTask(AGENT_ID, 0, 1 ether, true, bytes32(uint256(0)));

        assertEq(reputation.agentCount(), 1);
    }

    function test_recordTask_success() public {
        reputation.recordTask(AGENT_ID, 0, 1 ether, true, bytes32(uint256(0)));

        uint256 score = reputation.getScore(AGENT_ID);
        // First successful task should give a decent score
        assertTrue(score > 0, "Score should be positive");
        assertTrue(score <= 1000, "Score should not exceed 1000");
    }

    function test_recordTask_failure() public {
        reputation.recordTask(AGENT_ID, 0, 1 ether, false, bytes32(uint256(0)));

        uint256 score = reputation.getScore(AGENT_ID);
        assertEq(score, 0, "Failed task should give zero score");
    }

    function test_multipleTasks_improvesScore() public {
        // Record 10 successful tasks
        for (uint256 i = 0; i < 10; i++) {
            reputation.recordTask(AGENT_ID, 0, 1 ether, true, bytes32(i));
        }

        uint256 score = reputation.getScore(AGENT_ID);
        // With 100% success rate and decent volume, score should be high
        assertTrue(score >= 800, "10 successful tasks should give high score");
    }

    function test_mixedTasks_moderateScore() public {
        // 7 successes, 3 failures
        for (uint256 i = 0; i < 7; i++) {
            reputation.recordTask(AGENT_ID, 0, 1 ether, true, bytes32(i));
        }
        for (uint256 i = 0; i < 3; i++) {
            reputation.recordTask(AGENT_ID, 0, 1 ether, false, bytes32(i + 7));
        }

        uint256 score = reputation.getScore(AGENT_ID);
        // 70% success rate should give moderate score
        assertTrue(score > 400, "70% success should be above 400");
        assertTrue(score < 900, "70% success should be below 900");
    }

    function test_getTaskHistory() public {
        reputation.recordTask(AGENT_ID, 0, 1 ether, true, bytes32(uint256(0)));
        reputation.recordTask(AGENT_ID, 1, 2 ether, true, bytes32(uint256(1)));

        IAgentReputation.TaskRecord[] memory history = reputation.getTaskHistory(AGENT_ID);

        assertEq(history.length, 2);
        assertEq(history[0].taskType, 0);
        assertEq(history[0].value, 1 ether);
        assertTrue(history[0].success);
        assertEq(history[1].taskType, 1);
        assertEq(history[1].value, 2 ether);
    }

    function test_getRecentPerformance() public {
        // Record 5 successful, 1 failed
        for (uint256 i = 0; i < 5; i++) {
            reputation.recordTask(AGENT_ID, 0, 1 ether, true, bytes32(i));
        }
        reputation.recordTask(AGENT_ID, 0, 1 ether, false, bytes32(uint256(5)));

        (uint256 successRate, uint256 totalVolume) = reputation.getRecentPerformance(AGENT_ID, 6);

        // 5/6 = 83% success rate
        assertEq(successRate, 83);
        assertEq(totalVolume, 6 ether);
    }

    function test_getRecentPerformance_emptyHistory() public {
        (uint256 successRate, uint256 totalVolume) = reputation.getRecentPerformance(AGENT_ID, 10);

        assertEq(successRate, 0);
        assertEq(totalVolume, 0);
    }

    function test_getTier() public {
        // No tasks = newbie
        assertEq(reputation.getTier(AGENT_ID), "newbie");
    }

    function test_getTier_afterTasks() public {
        // Record many successful tasks to get to proven tier
        for (uint256 i = 0; i < 20; i++) {
            reputation.recordTask(AGENT_ID, 0, 1 ether, true, bytes32(i));
        }

        string memory tier = reputation.getTier(AGENT_ID);
        // Should be at least "proven" with consistent success
        assertTrue(
            keccak256(bytes(tier)) != keccak256(bytes("newbie")),
            "Should not be newbie after 20 successful tasks"
        );
    }

    function test_getTaskCount() public {
        assertEq(reputation.getTaskCount(AGENT_ID), 0);

        reputation.recordTask(AGENT_ID, 0, 1 ether, true, bytes32(uint256(0)));
        reputation.recordTask(AGENT_ID, 0, 1 ether, true, bytes32(uint256(1)));

        assertEq(reputation.getTaskCount(AGENT_ID), 2);
    }

    function test_multipleAgents() public {
        reputation.recordTask(1, 0, 1 ether, true, bytes32(uint256(0)));
        reputation.recordTask(2, 0, 1 ether, false, bytes32(uint256(1)));

        assertEq(reputation.agentCount(), 2);
        assertTrue(reputation.getScore(1) > 0);
        assertEq(reputation.getScore(2), 0);
    }

    function test_events() public {
        vm.expectEmit(true, false, false, true);
        emit IAgentReputation.TaskRecorded(AGENT_ID, 0, true, 1 ether);

        reputation.recordTask(AGENT_ID, 0, 1 ether, true, bytes32(uint256(0)));
    }

    function test_reputationIncreasesWithVolume() public {
        // Record tasks with different volumes
        reputation.recordTask(AGENT_ID, 0, 0.1 ether, true, bytes32(uint256(0)));
        uint256 scoreSmall = reputation.getScore(AGENT_ID);

        reputation.recordTask(AGENT_ID, 0, 10 ether, true, bytes32(uint256(1)));
        uint256 scoreLarge = reputation.getScore(AGENT_ID);

        // Higher volume should give higher score
        assertTrue(scoreLarge >= scoreSmall, "Higher volume should give higher or equal score");
    }
}
