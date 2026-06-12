// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import "forge-std/Test.sol";
import "../src/AgentIdentity.sol";
import "../src/AgentReputation.sol";
import "../src/DeFiGateway.sol";

contract DeFiGatewayTest is Test {
    AgentIdentity public identity;
    AgentReputation public reputation;
    DeFiGateway public gateway;

    address public owner;
    address public operator;

    uint256 public agentId;

    address constant TOKEN_IN = 0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48;
    address constant TOKEN_OUT = 0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2;

    function setUp() public {
        owner = address(this);
        operator = address(0x1);

        identity = new AgentIdentity();
        reputation = new AgentReputation(address(identity));
        gateway = new DeFiGateway(address(identity), address(reputation));

        string[] memory caps = new string[](2);
        caps[0] = "swap";
        caps[1] = "lend";
        agentId = identity.mintAgent("SwapBot", caps);

        // Boost reputation for testing: record 10 successful tasks
        for (uint256 i = 0; i < 10; i++) {
            reputation.recordTask(agentId, 2, 0.5 ether, true, bytes32(0));
        }
    }

    function _createOrder(uint256 amountIn) internal view returns (IDeFiGateway.SwapOrder memory) {
        return IDeFiGateway.SwapOrder({
            agentId: agentId,
            tokenIn: TOKEN_IN,
            tokenOut: TOKEN_OUT,
            amountIn: amountIn,
            minAmountOut: (amountIn * 990) / 1000,
            deadline: block.timestamp + 1 hours,
            extraData: ""
        });
    }

    function test_executeSwap_basic() public {
        IDeFiGateway.SwapOrder memory order = _createOrder(0.05 ether);
        (uint256 orderId, uint256 amountOut) = gateway.executeSwap(order);
        assertEq(orderId, 0, "First order should be ID 0");
        assertEq(amountOut, (0.05 ether * 997) / 1000, "Should apply 0.3% fee");
    }

    function test_executeSwap_recordsTask() public {
        IDeFiGateway.SwapOrder memory order = _createOrder(0.05 ether);
        gateway.executeSwap(order);
        uint256 score = reputation.getScore(agentId);
        assertTrue(score > 0, "Reputation should be updated");
    }

    function test_executeSwap_rejectsInvalidAgent() public {
        IDeFiGateway.SwapOrder memory order = _createOrder(0.05 ether);
        order.agentId = 999;
        vm.expectRevert("DeFiGateway: invalid agent");
        gateway.executeSwap(order);
    }

    function test_executeSwap_rejectsZeroAmount() public {
        IDeFiGateway.SwapOrder memory order = _createOrder(0);
        vm.expectRevert("DeFiGateway: zero amount");
        gateway.executeSwap(order);
    }

    function test_executeSwap_rejectsExpiredOrder() public {
        IDeFiGateway.SwapOrder memory order = _createOrder(0.05 ether);
        order.deadline = block.timestamp - 1;
        vm.expectRevert("DeFiGateway: expired order");
        gateway.executeSwap(order);
    }

    function test_multipleSwaps() public {
        for (uint256 i = 0; i < 3; i++) {
            IDeFiGateway.SwapOrder memory order = _createOrder(0.01 ether);
            gateway.executeSwap(order);
        }
        uint256 score = reputation.getScore(agentId);
        assertTrue(score > 100, "Score should increase with multiple swaps");
    }

    function test_swapEvents() public {
        IDeFiGateway.SwapOrder memory order = _createOrder(0.05 ether);
        vm.expectEmit(false, false, false, true);
        emit IDeFiGateway.SwapExecuted(agentId, 0, TOKEN_IN, TOKEN_OUT, 0.05 ether, (0.05 ether * 997) / 1000);
        gateway.executeSwap(order);
    }

    function test_totalSwaps() public {
        assertEq(gateway.totalSwaps(), 0, "Should start with 0 swaps");
        IDeFiGateway.SwapOrder memory order = _createOrder(0.05 ether);
        gateway.executeSwap(order);
        assertEq(gateway.totalSwaps(), 1, "Should have 1 swap");
    }

}
