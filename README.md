
UseLand is a decentralized smart contract system built on the Stacks blockchain that enables property owners to tokenize and lease temporary development rights for their land parcels. The platform facilitates flexible, time-bound agreements where landowners can grant usage rights to developers, farmers, or other parties without transferring permanent ownership.

## Core Functionality

### Property Registration
Landowners can register their properties with unique identifiers, location details, size specifications, and zoning information. Each property becomes a digital asset on the blockchain with verifiable ownership.

### Lease Management
The system supports creating time-bound leases with customizable terms including:
- Lease duration (start and end blocks)
- Monthly payment amounts
- Usage restrictions and permitted activities
- Deposit requirements
- Auto-renewal capabilities

### Payment Processing
Automated payment tracking ensures lessees maintain current status. The contract handles:
- Monthly payment collection
- Payment history recording
- Overdue payment detection
- Deposit management and refunds

### Rights Transfer
Temporary development rights can be transferred between parties while maintaining the original property ownership. All transfers are recorded immutably on-chain.

## Key Features

- **Transparent Ownership**: All property registrations and lease agreements are publicly verifiable
- **Automated Enforcement**: Smart contract logic ensures compliance with lease terms
- **Flexible Terms**: Customizable lease parameters to suit various use cases
- **Payment Security**: Deposits protect property owners while automatic refunds protect lessees
- **Time-Bound Access**: Leases automatically expire based on blockchain height
- **Activity Tracking**: Complete audit trail of all property and lease activities

## Use Cases

1. **Agricultural Leasing**: Farmers can lease land for seasonal crop cultivation
2. **Temporary Construction**: Developers can secure short-term building rights
3. **Event Hosting**: Lease property for festivals, markets, or temporary installations
4. **Resource Extraction**: Time-limited rights for mineral, timber, or other resource harvesting
5. **Research Projects**: Academic or commercial research requiring land access

## Technical Architecture

Built entirely in Clarity, Stacks' smart contract language, ensuring:
- Predictable execution
- Security through decidability
- Native Bitcoin settlement integration
- No external dependencies or oracle requirements

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm
- Basic understanding of Clarity and Stacks blockchain

### Installation

```bash
npm install
```

### Verification

```bash
clarinet check
```

### Testing

```bash
clarinet test
```

## Contract Structure

The main contract (`use-land-rights`) manages all core functionality through data maps and public functions that handle property registration, lease creation, payment processing, and rights management.

## Security Considerations

- Only property owners can create leases for their properties
- Only lessees can make lease payments
- Properties cannot be double-leased for overlapping periods
- All state changes emit events for transparency
- Deposits are held securely and released only when appropriate

## Future Enhancements

- Multi-party lease agreements
- Sub-leasing capabilities
- Dispute resolution mechanisms
- Integration with real-world property registries
- Enhanced payment scheduling options

## License

MIT License

## Contributing

Contributions welcome. Please ensure all contracts pass `clarinet check` before submitting.
