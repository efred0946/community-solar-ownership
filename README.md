# Community Solar Ownership Platform

A decentralized platform built on Stacks blockchain for managing shared ownership and benefits distribution in community solar projects, enabling transparent participation and fair energy credit allocation.

## Overview

This platform democratizes solar energy access by enabling communities to collectively invest in, own, and benefit from solar installations through blockchain-verified ownership shares and automated energy credit distribution.

## System Architecture

The platform consists of three core smart contracts working in harmony:

### 1. Ownership Shares Contract (`ownership-shares.clar`)
- **Share Issuance**: Create and distribute ownership tokens representing solar project stakes
- **Transfer Management**: Secure transfer of ownership shares between community members
- **Voting Rights**: Governance participation proportional to ownership percentage
- **Share Valuation**: Dynamic pricing based on project performance and market conditions

### 2. Energy Credits Contract (`energy-credits.clar`)
- **Production Tracking**: Monitor solar installation energy generation in real-time
- **Credit Distribution**: Automatically allocate energy credits to shareholders proportionally
- **Credit Trading**: Enable peer-to-peer trading of excess energy credits
- **Utility Integration**: Interface with utility companies for grid-tie settlements

### 3. Maintenance Fund Contract (`maintenance-fund.clar`)
- **Fund Collection**: Gather maintenance contributions from all shareholders
- **Expense Management**: Transparent tracking and approval of maintenance expenses
- **Contractor Payments**: Automated disbursement to approved maintenance providers
- **Reserve Fund**: Emergency fund for unexpected repairs and system upgrades

## Key Features

### Transparent Ownership
- **Blockchain-Verified Shares**: Immutable ownership records on Stacks blockchain
- **Fractional Ownership**: Enable participation with flexible investment amounts
- **Ownership History**: Complete transaction history for each ownership share
- **Democratic Governance**: Proportional voting on project decisions

### Fair Energy Distribution
- **Automatic Credits**: Energy production automatically distributed to owners
- **Real-Time Monitoring**: Integration with solar monitoring systems
- **Market Rate Pricing**: Energy credits valued at current utility rates
- **Excess Trading**: Surplus credits can be sold to other community members

### Community Management
- **Maintenance Scheduling**: Coordinated upkeep of solar installations
- **Cost Sharing**: Fair distribution of maintenance expenses among owners
- **Performance Reporting**: Regular updates on system performance and returns
- **Dispute Resolution**: On-chain voting for conflict resolution

## Smart Contract Functions

### Ownership Shares
- `issue-shares`: Create new ownership tokens for solar project participants
- `transfer-shares`: Secure transfer of ownership between community members
- `get-share-balance`: Query individual ownership percentage and voting power
- `calculate-dividends`: Determine energy credit allocation based on ownership

### Energy Credits
- `distribute-credits`: Allocate energy production credits to all shareholders
- `trade-credits`: Facilitate peer-to-peer trading of excess energy credits
- `redeem-credits`: Convert credits to utility bill reductions or cash payments
- `update-production`: Record new energy generation data from solar systems

### Maintenance Fund
- `contribute-to-fund`: Required contributions from shareholders for upkeep
- `submit-expense`: Maintenance providers submit work invoices for approval
- `approve-expense`: Community voting on maintenance expenditure approval
- `disburse-payment`: Automatic payment to approved maintenance providers

## Getting Started

### Prerequisites
- [Clarinet](https://docs.hiro.so/clarinet/) - Stacks smart contract development tool
- [Node.js](https://nodejs.org/) - For running tests and utilities
- [Stacks Wallet](https://wallet.hiro.so/) - For interacting with deployed contracts

### Installation
```bash
# Clone the repository
git clone https://github.com/efred0946/community-solar-ownership.git

# Navigate to project directory
cd community-solar-ownership

# Install dependencies
npm install

# Check contract syntax
clarinet check
```

### Testing
```bash
# Run all tests
npm test

# Run specific contract tests
clarinet test tests/ownership-shares_test.ts
clarinet test tests/energy-credits_test.ts
clarinet test tests/maintenance-fund_test.ts
```

### Deployment
```bash
# Deploy to testnet
clarinet deploy --testnet

# Deploy to mainnet (requires additional configuration)
clarinet deploy --mainnet
```

## Usage Examples

### Purchasing Solar Shares
```clarity
(contract-call? .ownership-shares issue-shares 
  'SP1INVESTOR123...
  u1000 ;; $1000 investment
  u50)  ;; 5% ownership share
```

### Recording Energy Production
```clarity
(contract-call? .energy-credits update-production
  u2500 ;; 2500 kWh generated
  u1640995200) ;; timestamp
```

### Contributing to Maintenance Fund
```clarity
(contract-call? .maintenance-fund contribute-to-fund
  u100000000) ;; 100 STX contribution
```

## Data Structures

### Ownership Share
```clarity
{
  owner: principal,
  share-percentage: uint,
  purchase-date: uint,
  investment-amount: uint,
  voting-power: uint,
  dividend-earned: uint
}
```

### Energy Credit Record
```clarity
{
  period: uint,
  total-production: uint,
  credit-rate: uint,
  distribution-date: uint,
  shareholders-count: uint
}
```

### Maintenance Expense
```clarity
{
  contractor: principal,
  description: (string-ascii 256),
  amount: uint,
  approval-votes: uint,
  status: (string-ascii 16),
  completion-date: uint
}
```

## Economic Model

### Ownership Structure
- **Initial Investment**: Community members purchase ownership shares based on contribution
- **Proportional Benefits**: Energy credits and voting rights proportional to ownership
- **Share Transferability**: Ownership can be transferred with community approval
- **Dividend Distribution**: Quarterly distribution of energy production value

### Revenue Streams
- **Energy Sales**: Excess energy sold to utility companies at market rates
- **Carbon Credits**: Environmental credits from renewable energy generation
- **Grid Services**: Revenue from providing grid stability services
- **Government Incentives**: Tax credits and rebates passed through to shareholders

### Cost Management
- **Installation Costs**: Initial solar system installation shared among founders
- **Ongoing Maintenance**: Regular upkeep costs distributed proportionally
- **Insurance Premiums**: System protection insurance shared by all owners
- **Administrative Fees**: Minimal blockchain transaction and management costs

## Security & Governance

### Access Control
- **Multi-Signature Requirements**: Major decisions require community consensus
- **Role-Based Permissions**: Different access levels for owners, operators, and contractors
- **Emergency Procedures**: Fail-safe mechanisms for critical system issues
- **Audit Trail**: Complete blockchain record of all transactions and decisions

### Risk Management
- **Insurance Coverage**: Comprehensive protection against system damage and theft
- **Performance Guarantees**: Warranties on solar equipment and installation quality
- **Dispute Resolution**: Democratic voting system for conflict resolution
- **Legal Compliance**: Adherence to local energy regulations and utility requirements

## Environmental Impact

- **Carbon Reduction**: Measurable reduction in community carbon footprint
- **Renewable Energy**: 100% clean energy from solar installations
- **Local Generation**: Reduced transmission losses from distributed generation
- **Community Resilience**: Increased energy independence and grid stability

## Future Enhancements

- **Battery Storage Integration**: Add energy storage for improved grid independence
- **Smart Grid Integration**: Advanced grid-tie features and demand response
- **Mobile Application**: User-friendly app for monitoring and management
- **Multi-Project Support**: Platform expansion to support multiple solar installations
- **IoT Integration**: Real-time monitoring and automated system optimization
- **Cross-Platform Trading**: Energy credit exchange with other renewable projects

## Contributing

We welcome contributions from the community! Please read our contributing guidelines and submit pull requests for any improvements.

1. Fork the repository
2. Create a feature branch
3. Make your changes with tests
4. Submit a pull request with detailed description

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## Contact

For questions, suggestions, or support, please contact:
- GitHub Issues: [Create an issue](https://github.com/efred0946/community-solar-ownership/issues)
- Email: efred0946@gmail.com

## Acknowledgments

- Stacks Foundation for blockchain infrastructure
- Community solar pioneers and advocates
- Open source contributors and renewable energy enthusiasts

---

*Empowering communities through shared renewable energy ownership* ☀️