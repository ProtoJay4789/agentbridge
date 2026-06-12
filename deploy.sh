#!/bin/bash
# deploy.sh — Deploy AgentBridge contracts to Base Sepolia testnet
set -euo pipefail

# ──────────────────────────────────────────────
# Configuration
# ──────────────────────────────────────────────
RPC_URL="${RPC_URL:-https://sepolia.base.org}"
PRIVATE_KEY="${PRIVATE_KEY:?Set PRIVATE_KEY env var}"
ETHERSCAN_KEY="${ETHERSCAN_KEY:-}"

echo "╔══════════════════════════════════════╗"
echo "║   AgentBridge — Base Sepolia Deploy  ║"
echo "╚══════════════════════════════════════╝"
echo ""
echo "RPC URL:    $RPC_URL"
echo ""

# ──────────────────────────────────────────────
# Step 1: Deploy AgentIdentity
# ──────────────────────────────────────────────
echo "→ Deploying AgentIdentity..."
IDENTITY_ADDR=$(forge create src/AgentIdentity.sol:AgentIdentity \
    --rpc-url "$RPC_URL" \
    --private-key "$PRIVATE_KEY" \
    --json | jq -r '.deployedTo')
echo "  ✓ AgentIdentity deployed at: $IDENTITY_ADDR"

# ──────────────────────────────────────────────
# Step 2: Deploy AgentReputation
# ──────────────────────────────────────────────
echo "→ Deploying AgentReputation..."
REPUTATION_ADDR=$(forge create src/AgentReputation.sol:AgentReputation \
    --constructor-args "$IDENTITY_ADDR" \
    --rpc-url "$RPC_URL" \
    --private-key "$PRIVATE_KEY" \
    --json | jq -r '.deployedTo')
echo "  ✓ AgentReputation deployed at: $REPUTATION_ADDR"

# ──────────────────────────────────────────────
# Step 3: Deploy DeFiGateway
# ──────────────────────────────────────────────
echo "→ Deploying DeFiGateway..."
GATEWAY_ADDR=$(forge create src/DeFiGateway.sol:DeFiGateway \
    --constructor-args "$IDENTITY_ADDR" "$REPUTATION_ADDR" \
    --rpc-url "$RPC_URL" \
    --private-key "$PRIVATE_KEY" \
    --json | jq -r '.deployedTo')
echo "  ✓ DeFiGateway deployed at: $GATEWAY_ADDR"

# ──────────────────────────────────────────────
# Summary
# ──────────────────────────────────────────────
echo ""
echo "╔══════════════════════════════════════╗"
echo "║         Deployment Complete          ║"
echo "╚══════════════════════════════════════╝"
echo ""
echo "Contract Addresses (Base Sepolia):"
echo "  AgentIdentity:   $IDENTITY_ADDR"
echo "  AgentReputation:  $REPUTATION_ADDR"
echo "  DeFiGateway:     $GATEWAY_ADDR"
echo ""

# ──────────────────────────────────────────────
# Step 4: Verify on Basescan (if key provided)
# ──────────────────────────────────────────────
if [ -n "$ETHERSCAN_KEY" ]; then
    echo "→ Verifying contracts on Basescan..."
    
    forge verify-contract "$IDENTITY_ADDR" src/AgentIdentity.sol:AgentIdentity \
        --chain-id 84532 \
        --etherscan-api-key "$ETHERSCAN_KEY" || echo "  ⚠ Identity verification failed"
    
    forge verify-contract "$REPUTATION_ADDR" src/AgentReputation.sol:AgentReputation \
        --chain-id 84532 \
        --constructor-args "$(cast abi-encode 'constructor(address)' "$IDENTITY_ADDR")" \
        --etherscan-api-key "$ETHERSCAN_KEY" || echo "  ⚠ Reputation verification failed"
    
    forge verify-contract "$GATEWAY_ADDR" src/DeFiGateway.sol:DeFiGateway \
        --chain-id 84532 \
        --constructor-args "$(cast abi-encode 'constructor(address,address)' "$IDENTITY_ADDR" "$REPUTATION_ADDR")" \
        --etherscan-api-key "$ETHERSCAN_KEY" || echo "  ⚠ Gateway verification failed"
    
    echo "  ✓ Verification complete"
fi

echo ""
echo "Save these addresses for your .env file:"
echo "AGENT_IDENTITY=$IDENTITY_ADDR"
echo "AGENT_REPUTATION=$REPUTATION_ADDR"
echo "DEFI_GATEWAY=$GATEWAY_ADDR"
