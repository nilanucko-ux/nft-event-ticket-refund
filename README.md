
## Overview

This system allows event organizers to create events, mint tickets as NFTs, and automatically process refunds to ticket holders if an event gets canceled. Each ticket is represented as a unique non-fungible token that carries event-specific metadata and serves as proof of purchase.

## Core Features

### Event Management
- Event organizers can create new events with specific details (date, venue, capacity)
- Set ticket pricing and maximum capacity
- Cancel events when necessary
- Track ticket sales and revenue

### Ticket NFT System
- Each ticket is minted as a unique NFT
- Tickets contain event ID, seat/ticket number, and purchase price
- Transfer capabilities for secondary market support
- Ownership verification for event entry

### Automated Refund Processing
- When events are canceled, ticket holders can claim full refunds
- Refund amounts are tracked per ticket
- Once refunded, tickets become non-transferable
- Protection against double-refund claims

### Security Features
- Only event organizers can cancel their own events
- Tickets can only be refunded once
- Contract owner oversight for platform integrity
- Balance management prevents overdrafts

## Contract Data Structures

### Events
Each event stores:
- Organizer principal
- Event name and description
- Ticket price
- Maximum capacity and current sales
- Event status (active/canceled)
- Total revenue and refund tracking

### Tickets (NFTs)
Each ticket contains:
- Unique ticket ID
- Associated event ID
- Ticket number (for seat assignments)
- Purchase price
- Refund status
- Current owner

## User Roles

**Contract Owner**: Platform administrator with oversight capabilities

**Event Organizers**: Create and manage events, receive ticket revenue, can cancel events

**Ticket Holders**: Purchase tickets, receive refunds if events are canceled, can transfer tickets

## Usage Flow

1. Event organizer creates an event with pricing and capacity
2. Users purchase tickets by minting NFTs and paying the ticket price
3. Ticket ownership is recorded on-chain
4. If event proceeds, tickets serve as admission proof
5. If event is canceled, ticket holders claim refunds for the original purchase price
6. Refunded tickets are marked and cannot be refunded again

## Technical Details

- Built with Clarity smart contract language
- Follows SIP-009 NFT trait principles
- Handles STX token transfers for payments and refunds
- Implements proper error handling and validation
- Event and ticket IDs auto-increment for uniqueness

## Error Codes

- `u100`: Unauthorized access
- `u101`: Event not found
- `u102`: Ticket not found
- `u103`: Event at capacity
- `u104`: Incorrect payment amount
- `u105`: Ticket already refunded
- `u106`: Event not canceled
- `u107`: Not ticket owner
- `u108`: Invalid parameters

## Development

This project uses Clarinet for Clarity smart contract development and testing.

### Prerequisites
- Clarinet CLI installed
- Basic understanding of Clarity and blockchain concepts

### Setup
```bash
clarinet check
clarinet test
```

### Testing
Run the test suite to verify all functionality including event creation, ticket minting, transfers, and refund processing.

## License

MIT License
