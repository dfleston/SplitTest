package main

import (
	"fmt"
	"os"
	"time"

	lightningd "github.com/fiatjaf/lightningd-gjson-rpc"
	"github.com/tidwall/gjson"
)

// Split definition
type Split struct {
	Wallet     string
	Percentage float64
}

func main() {
	fmt.Println("🚀 AudioZap Bot: Multi-Wallet Split Logic starting...")

	// Configurable wallets (simulated addresses)
	splits := []Split{
		{Wallet: "artist_node_id", Percentage: 0.80},   // Artist gets 80%
		{Wallet: "producer_node_id", Percentage: 0.15}, // Producer gets 15%
		{Wallet: "platform_node_id", Percentage: 0.05}, // Platform gets 5%
	}

	// Connect to CLN RPC
	socketPath := os.Getenv("CLN_RPC_SOCKET")
	if socketPath == "" {
		socketPath = "/root/.lightning/regtest/lightning-rpc"
	}

	client := &lightningd.Client{
		Path: socketPath,
	}

	fmt.Printf("Monitoring CLN at: %s\n", socketPath)
	fmt.Println("Configured Splits:")
	for _, s := range splits {
		fmt.Printf(" - %s: %.0f%%\n", s.Wallet, s.Percentage*100)
	}

	// Track processed invoices to avoid duplicate processing
	processed := make(map[string]bool)

	// Monitoring loop
	for {
		// Poll all invoices (in production, use 'waitanyinvoice' for efficiency)
		res, err := client.Call("listinvoices")
		if err != nil {
			fmt.Printf("❌ Error calling CLN: %v\n", err)
		} else {
			invoices := gjson.Get(res.String(), "invoices")
			invoices.ForEach(func(key, value gjson.Result) bool {
				status := value.Get("status").String()
				label := value.Get("label").String()
				amountMsat := value.Get("amount_received_msat").Float()
				desc := value.Get("description").String()

				// Process newly paid invoices
				if status == "paid" && !processed[label] {
					fmt.Printf("✅ Payment detected! Label: %s\n", label)
					fmt.Printf("   Description: %s\n", desc)
					fmt.Printf("   Amount: %.0f msat. Executing split...\n", amountMsat)

					for _, s := range splits {
						share := float64(amountMsat) * s.Percentage
						fmt.Printf(" 💸 Sending %.0f msat to %s (%.0f%%)\n", share, s.Wallet, s.Percentage*100)
						// In a real setup, we would call:
						// client.Call("keysend", s.Wallet, share)
					}

					// Mark as processed
					processed[label] = true
					fmt.Println("✨ Split complete!")
				}
				return true
			})
		}

		time.Sleep(5 * time.Second)
	}
}
