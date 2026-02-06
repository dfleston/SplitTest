#!/bin/bash
set -e

echo "🧹 Cleaning up previous state..."
docker-compose down -v --remove-orphans 2>/dev/null || true

echo "🚀 Starting AudioZap Test Stack..."
docker-compose up -d --build

echo "⏳ Waiting for bitcoind to be ready..."
until docker exec az-bitcoind bitcoin-cli -regtest -rpcuser=user -rpcpassword=password getblockchaininfo > /dev/null 2>&1; do
    sleep 2
done
echo "✅ bitcoind is ready!"

echo "⏳ Waiting for CLN nodes to be ready..."
sleep 10

# Wait for az-cln to be responsive
until docker exec az-cln lightning-cli --network=regtest getinfo > /dev/null 2>&1; do
    echo "   Waiting for az-cln..."
    sleep 3
done
echo "✅ az-cln is ready!"

# Wait for az-cln-payer to be responsive
until docker exec az-cln-payer lightning-cli --network=regtest getinfo > /dev/null 2>&1; do
    echo "   Waiting for az-cln-payer..."
    sleep 3
done
echo "✅ az-cln-payer is ready!"

echo "💰 Creating miner wallet and funding nodes..."
docker exec az-bitcoind bitcoin-cli -regtest -rpcuser=user -rpcpassword=password createwallet "miner" 2>/dev/null || true

# Generate 101 blocks to unlock coinbase funds
MINER_ADDR=$(docker exec az-bitcoind bitcoin-cli -regtest -rpcuser=user -rpcpassword=password getnewaddress)
echo "   Mining 101 blocks to $MINER_ADDR..."
docker exec az-bitcoind bitcoin-cli -regtest -rpcuser=user -rpcpassword=password generatetoaddress 101 "$MINER_ADDR" > /dev/null

echo "💰 Funding the Studio Node (az-cln)..."
CLN_ADDR=$(docker exec az-cln lightning-cli --network=regtest newaddr | jq -r '.p2tr')
echo "   CLN address: $CLN_ADDR"
docker exec az-bitcoind bitcoin-cli -regtest -rpcuser=user -rpcpassword=password sendtoaddress "$CLN_ADDR" 1.0
docker exec az-bitcoind bitcoin-cli -regtest -rpcuser=user -rpcpassword=password generatetoaddress 1 "$MINER_ADDR" > /dev/null

echo "💰 Funding the Payer Node (az-cln-payer)..."
PAYER_ADDR=$(docker exec az-cln-payer lightning-cli --network=regtest newaddr | jq -r '.p2tr')
echo "   Payer address: $PAYER_ADDR"
docker exec az-bitcoind bitcoin-cli -regtest -rpcuser=user -rpcpassword=password sendtoaddress "$PAYER_ADDR" 1.0
docker exec az-bitcoind bitcoin-cli -regtest -rpcuser=user -rpcpassword=password generatetoaddress 6 "$MINER_ADDR" > /dev/null

echo "⏳ Waiting for funds to be confirmed..."
sleep 5

echo "🔗 Connecting nodes and opening channel..."
STUDIO_ID=$(docker exec az-cln lightning-cli --network=regtest getinfo | jq -r '.id')
echo "   Studio Node ID: $STUDIO_ID"

# Wait for payer node to sync and have confirmed funds
echo "⏳ Waiting for payer node to sync and confirm funds..."
until docker exec az-cln-payer lightning-cli --network=regtest listfunds | jq -e '.outputs | length > 0' > /dev/null 2>&1; do
    echo "   Waiting for funds to appear in payer wallet..."
    docker exec az-bitcoind bitcoin-cli -regtest -rpcuser=user -rpcpassword=password generatetoaddress 1 "$MINER_ADDR" > /dev/null
    sleep 3
done
echo "✅ Payer has confirmed funds!"

docker exec az-cln-payer lightning-cli --network=regtest connect "$STUDIO_ID" az-cln 9735
sleep 2

echo "   Opening channel from payer to studio..."
docker exec az-cln-payer lightning-cli --network=regtest fundchannel "$STUDIO_ID" 500000

echo "⛏️ Confirming channel (mining 6 blocks)..."
docker exec az-bitcoind bitcoin-cli -regtest -rpcuser=user -rpcpassword=password generatetoaddress 6 "$MINER_ADDR" > /dev/null

echo "⏳ Waiting for channel to be active..."
sleep 5

echo "🏷️ Creating BOLT12 Offer on Studio Node..."
OFFER=$(docker exec az-cln lightning-cli --network=regtest offer amount=1000msat description="Song: Twisted Logic" | jq -r '.bolt12')

echo ""
echo "============================================"
echo "✅ AudioZap Test Stack is READY!"
echo "============================================"
echo ""
echo "BOLT12 Offer: $OFFER"
echo ""
echo "To test a payment, run:"
echo "  docker exec az-cln-payer lightning-cli --network=regtest fetchinvoice \"$OFFER\""
echo ""
echo "Then pay the returned invoice:"
echo "  docker exec az-cln-payer lightning-cli --network=regtest pay <INVOICE>"
echo ""
echo "Watch bot logs:"
echo "  docker logs -f az-bot"
echo ""
