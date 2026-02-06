# AudioZap Quickstart: Multi-Wallet Split Zap Test

This guide will walk you through a complete test of the AudioZap system, simulating a payment that gets automatically split between three defined wallets.

## 1. Initiate the Containers
First, start the entire stack including the bitcoind node, two CLN nodes, and the AudioZap bot.

```bash
cd audiozap-test
./setup.sh
```
*Wait for the script to finish. It will fund the nodes, open a channel, and generate a BOLT12 offer.*

---

## 2. Verify the Nodes & Wallets
The setup includes:
- **Studio Node (`az-cln`)**: The destination of the initial zap.
- **Payer Node (`az-cln-payer`)**: The node that will perform the zap.
- **Three Virtual Wallets** (defined in `bot/main.go`):
  - **Artist**: 80%
  - **Producer**: 15%
  - **Platform**: 5%

---

## 3. The Split Logic
The logic is handled by the `az-bot` container. You can view the current configuration by checking its logs:

```bash
docker logs az-bot
```
*You should see:*
```text
🚀 AudioZap Bot: Multi-Wallet Split Logic starting...
Monitoring CLN at: /root/.lightning/regtest/lightning-rpc
Configured Splits:
 - artist_node_id: 80%
 - producer_node_id: 15%
 - platform_node_id: 5%
```

---

## 4. Try the Zap
Now, use the **Payer Node** to pay the **Studio Node's** BOLT12 offer.

1. **Get the Offer string** from the end of the `./setup.sh` output.
2. **Execute the payment**:
   ```bash
   docker exec az-cln-payer lightning-cli --network=regtest pay <OFFER_STRING>
   ```

3. **Verify the Split**:
   Check the bot logs to see it detecting the payment and executing the virtual splits:
   ```bash
   docker logs -f az-bot
   ```
   *You search for:*
   ```text
   ✅ Payment detected! Amount: 1000 msat. Executing splitting...
    💸 Sending 800 msat to artist_node_id (80%)
    💸 Sending 150 msat to producer_node_id (15%)
    💸 Sending 50 msat to platform_node_id (5%)
   ```

---

## 5. Reset Environment
To start over with a fresh state:
```bash
docker-compose down -v
```
