# StackLotto

A decentralized weekly lottery draw system built on the Stacks blockchain with ticket NFTs and verifiable random number generation.

## Description

StackLotto is a transparent and fair lottery system that allows users to purchase lottery tickets as NFTs, participate in weekly draws, and win prizes through verifiable random number generation. The system leverages Clarity smart contracts to ensure trustless operation and immutable draw results.

## Features

- **NFT Lottery Tickets**: Each lottery ticket is minted as a unique Non-Fungible Token (NFT)
- **Weekly Draw System**: Configurable draw periods with automatic prize pool management
- **Verifiable Randomness**: Uses Stacks blockchain VRF (Verifiable Random Function) for fair winner selection
- **Transparent Prize Distribution**: All prize pools and winners are recorded on-chain
- **Transferable Tickets**: Lottery tickets can be transferred between users as standard NFTs
- **Multi-Draw Support**: Supports multiple sequential lottery draws
- **User Tracking**: Track ticket purchases per user for each draw

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity 2
- **Epoch**: 2.5
- **Contract Name**: StackLotto
- **Token Standard**: Non-Fungible Token (NFT)
- **Ticket Price**: 1 STX (1,000,000 microSTX)
- **Max Tickets Per Draw**: 1,000

### Contract Architecture

The contract uses the following data structures:

- **NFT**: `lottery-ticket` - Unique tokens representing lottery tickets
- **Data Variables**:
  - `current-draw-id`: Tracks the current active draw
  - `next-ticket-id`: Auto-incrementing ticket identifier
  - `contract-balance`: Total STX held by the contract

- **Data Maps**:
  - `draws`: Stores draw information (start/end blocks, prize pool, winners)
  - `ticket-info`: Maps ticket IDs to owner and draw information
  - `draw-tickets`: Lists all ticket IDs for each draw
  - `user-draw-tickets`: Tracks user ticket counts per draw

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- [Stacks CLI](https://docs.stacks.co/docs/write-smart-contracts/cli-wallet-quickstart) (optional, for deployment)
- Node.js and npm (for testing and deployment scripts)

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd StackLotto
```

2. Navigate to the contract directory:
```bash
cd StackLotto_contract
```

3. Install dependencies and verify setup:
```bash
clarinet check
```

4. Run tests (if available):
```bash
clarinet test
```

## Usage Examples

### Starting a New Draw

Only the contract owner can initiate a new draw. The duration is specified in blocks (approximately 10 minutes per block on Stacks).

```clarity
;; Start a draw that lasts for 1 week (1008 blocks)
(contract-call? .StackLotto start-new-draw u1008)
```

### Purchasing a Ticket

Users can purchase tickets during an active draw by sending 1 STX:

```clarity
;; Buy a lottery ticket for the current draw
(contract-call? .StackLotto buy-ticket)
```

### Executing the Draw

After the draw period ends, the contract owner executes the draw to select a winner:

```clarity
;; Execute draw #1
(contract-call? .StackLotto execute-draw u1)
```

### Claiming Prize

The winner can claim their prize after the draw is executed:

```clarity
;; Winner claims prize from draw #1
(contract-call? .StackLotto claim-prize u1)
```

### Reading Draw Information

Query current or past draw information:

```clarity
;; Get current draw details
(contract-call? .StackLotto get-current-draw)

;; Get specific draw by ID
(contract-call? .StackLotto get-draw u1)

;; Check if draw is active
(contract-call? .StackLotto is-draw-active u1)
```

### Checking Ticket Information

```clarity
;; Get ticket details
(contract-call? .StackLotto get-ticket-info u1)

;; Get user's ticket count for a draw
(contract-call? .StackLotto get-user-tickets <principal> u1)

;; Get all tickets for a draw
(contract-call? .StackLotto get-draw-tickets u1)
```

## Contract Functions Documentation

### Public Functions

#### `start-new-draw`
```clarity
(define-public (start-new-draw (duration-blocks uint)))
```
Initializes a new lottery draw. Only callable by contract owner.

**Parameters:**
- `duration-blocks`: Number of blocks the draw will remain active

**Returns:** `(response uint uint)` - New draw ID on success

**Errors:**
- `err-owner-only` (u100): Caller is not the contract owner

---

#### `buy-ticket`
```clarity
(define-public (buy-ticket))
```
Purchases a lottery ticket for the current active draw. Transfers 1 STX from caller to contract and mints an NFT ticket.

**Returns:** `(response uint uint)` - Ticket ID on success

**Errors:**
- `err-not-found` (u101): No active draw exists
- `err-draw-not-active` (u104): Draw period has ended or not started
- `err-transfer-failed` (u109): STX transfer failed
- `err-no-tickets` (u108): Maximum tickets reached (1000)

---

#### `execute-draw`
```clarity
(define-public (execute-draw (draw-id uint)))
```
Executes the lottery draw and selects a winner using verifiable randomness. Only callable by contract owner after draw end block.

**Parameters:**
- `draw-id`: ID of the draw to execute

**Returns:** `(response uint uint)` - Winner ticket ID on success

**Errors:**
- `err-owner-only` (u100): Caller is not the contract owner
- `err-not-found` (u101): Draw does not exist
- `err-draw-not-ended` (u105): Draw period has not ended yet
- `err-already-drawn` (u106): Draw has already been executed
- `err-no-tickets` (u108): No tickets were sold for this draw

---

#### `claim-prize`
```clarity
(define-public (claim-prize (draw-id uint)))
```
Allows the winner to claim their prize. Only the owner of the winning ticket can claim.

**Parameters:**
- `draw-id`: ID of the draw to claim prize from

**Returns:** `(response uint uint)` - Prize amount on success

**Errors:**
- `err-not-found` (u101): Draw does not exist or has no winner
- `err-invalid-ticket` (u103): Ticket information not found
- `err-draw-not-active` (u104): Draw has not been executed yet
- `err-owner-only` (u100): Caller does not own the winning ticket

---

#### `transfer`
```clarity
(define-public (transfer (token-id uint) (sender principal) (recipient principal)))
```
Transfers a lottery ticket NFT to another user.

**Parameters:**
- `token-id`: ID of the ticket to transfer
- `sender`: Current owner (must be tx-sender)
- `recipient`: New owner

**Returns:** `(response bool uint)` - Success status

---

### Read-Only Functions

#### `get-current-draw`
Returns information about the current active draw.

**Returns:** `(optional {...})` - Draw data or none

---

#### `get-draw`
```clarity
(define-read-only (get-draw (draw-id uint)))
```
Returns information about a specific draw.

**Parameters:**
- `draw-id`: ID of the draw

**Returns:** `(optional {...})` - Draw data containing:
- `start-block`: Block height when draw started
- `end-block`: Block height when draw ends
- `prize-pool`: Total STX in prize pool
- `total-tickets`: Number of tickets sold
- `is-drawn`: Whether draw has been executed
- `winner-ticket-id`: Winning ticket ID (optional)
- `random-seed`: Random seed used for selection (optional)

---

#### `get-ticket-info`
```clarity
(define-read-only (get-ticket-info (ticket-id uint)))
```
Returns information about a specific ticket.

**Returns:** `(optional {...})` - Ticket data containing draw-id, owner, and purchase-block

---

#### `get-draw-tickets`
```clarity
(define-read-only (get-draw-tickets (draw-id uint)))
```
Returns list of all ticket IDs for a specific draw.

**Returns:** `(optional (list 1000 uint))` - List of ticket IDs

---

#### `get-user-tickets`
```clarity
(define-read-only (get-user-tickets (user principal) (draw-id uint)))
```
Returns the number of tickets a user has purchased for a specific draw.

**Returns:** `uint` - Ticket count

---

#### `get-ticket-price`
Returns the current ticket price.

**Returns:** `(response uint uint)` - Price in microSTX (1,000,000)

---

#### `get-contract-balance`
Returns the total STX balance held by the contract.

**Returns:** `(response uint uint)` - Balance in microSTX

---

#### `get-current-draw-id`
Returns the ID of the current active draw.

**Returns:** `(response uint uint)` - Draw ID

---

#### `is-draw-active`
```clarity
(define-read-only (is-draw-active (draw-id uint)))
```
Checks if a draw is currently active (within the draw period and not yet executed).

**Returns:** `(response bool uint)` - True if active

---

#### NFT Trait Functions

- `get-last-token-id`: Returns the last minted ticket ID
- `get-token-uri`: Returns the metadata URI for a ticket
- `get-owner`: Returns the owner of a specific ticket

## Deployment Guide

### Testnet Deployment

1. Configure your testnet wallet in `settings/Testnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

### Mainnet Deployment

1. Review and update `settings/Mainnet.toml` with production settings

2. Test thoroughly on testnet first

3. Deploy to mainnet:
```bash
clarinet deployments generate --mainnet
clarinet deployments apply --mainnet
```

4. Verify contract deployment on Stacks Explorer

### Post-Deployment Steps

1. Initialize the first draw:
```bash
# Using Stacks CLI
stx call <contract-address> StackLotto start-new-draw -e '(u1008)'
```

2. Monitor the contract on the Stacks blockchain explorer

3. Set up monitoring for draw executions and prize claims

## Security Notes

### Random Number Generation

The contract uses a combination of block hash and VRF seed for randomness:
- Block header hash from previous block
- VRF seed from previous block
- Draw ID
- Current block height

This approach provides sufficient randomness for lottery purposes while being verifiable on-chain. However, note that miners have limited influence on block hashes.

### Important Considerations

1. **Owner Privileges**: The contract owner has significant control:
   - Starting new draws
   - Executing draws
   - Consider implementing time-locks or multi-sig for production

2. **Ticket Limit**: Maximum 1,000 tickets per draw due to list size constraints
   - Consider splitting into multiple draws if demand exceeds this limit

3. **Prize Pool Security**:
   - Prizes are locked in the contract until claimed
   - Unclaimed prizes remain in the contract balance
   - Consider implementing expiration for unclaimed prizes

4. **Block Height Dependencies**:
   - Draw timing depends on block production (approximately 10 minutes per block)
   - Network congestion may affect timing precision

5. **No Pause Mechanism**:
   - Contract cannot be paused once deployed
   - Ensure thorough testing before mainnet deployment

6. **Transfer During Active Draw**:
   - Tickets can be transferred while a draw is active
   - Ensure users understand the new owner becomes eligible for prizes

### Best Practices

- Always test on testnet before mainnet deployment
- Implement monitoring for draw executions
- Set reasonable draw durations (e.g., 1 week = 1,008 blocks)
- Consider implementing a house fee mechanism for sustainability
- Add event emission for better front-end integration
- Implement access control improvements for production use

## Error Codes

| Code | Name | Description |
|------|------|-------------|
| u100 | err-owner-only | Operation restricted to contract owner |
| u101 | err-not-found | Requested resource not found |
| u102 | err-already-exists | Resource already exists |
| u103 | err-invalid-ticket | Invalid ticket ID |
| u104 | err-draw-not-active | Draw is not active or not started |
| u105 | err-draw-not-ended | Draw period has not ended |
| u106 | err-already-drawn | Draw has already been executed |
| u107 | err-insufficient-payment | Payment amount is insufficient |
| u108 | err-no-tickets | No tickets available or sold |
| u109 | err-transfer-failed | STX transfer failed |

## License

[Add your license information here]

## Contributing

[Add contribution guidelines here]

## Support

[Add support contact information here]
