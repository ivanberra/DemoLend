# DemoLend

A decentralized lending protocol on Stacks blockchain with democratic governance, allowing community-controlled lending parameters and transparent financial operations.

## Overview

DemoLend is a DeFi lending smart contract that enables users to:
- **Deposit STX** to earn interest from borrowers
- **Borrow STX** against collateral with competitive rates
- **Participate in governance** to control protocol parameters
- **Vote on proposals** that shape the protocol's future

The protocol features democratic governance where users with deposits and borrowing activity gain voting power to influence key parameters like interest rates, liquidation thresholds, and protocol fees.

## Key Features

### 🏦 Lending & Borrowing
- **Deposit STX**: Earn interest on deposited STX tokens
- **Collateralized Borrowing**: Borrow STX against 150% collateral requirement
- **Flexible Repayment**: Repay loans with accrued interest at any time
- **Collateral Management**: Add or remove collateral as needed

### 🗳️ Democratic Governance
- **Community Proposals**: Create proposals to modify protocol parameters
- **Weighted Voting**: Voting power based on deposits and borrowing activity
- **Parameter Control**: Community controls interest rates, liquidation thresholds, and fees
- **Transparent Execution**: All governance changes are transparent and verifiable

### 📊 Advanced Features
- **Interest Calculation**: Dynamic interest rates based on utilization
- **Liquidation Protection**: 150% collateralization ratio with 120% liquidation threshold
- **Protocol Fees**: Low 0.5% protocol fee structure
- **Governance Power**: Users earn governance influence through platform participation

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity 2.0
- **Epoch**: 2.5
- **Default Collateral Ratio**: 150%
- **Liquidation Threshold**: 120%
- **Base Interest Rate**: 5% APR
- **Protocol Fee**: 0.5%
- **Voting Period**: ~1 day (144 blocks)

## Installation

### Prerequisites
- [Clarinet CLI](https://github.com/hirosystems/clarinet) installed
- Node.js 16+ for running tests
- Stacks wallet for interaction

### Setup
1. **Clone the repository**:
   ```bash
   git clone <repository-url>
   cd DemoLend
   ```

2. **Navigate to contract directory**:
   ```bash
   cd DemoLend_contract
   ```

3. **Install dependencies**:
   ```bash
   npm install
   ```

4. **Run tests**:
   ```bash
   npm test
   ```

5. **Start Clarinet console**:
   ```bash
   clarinet console
   ```

## Contract Functions

### Lending Functions

#### `(deposit (amount uint))`
Deposit STX tokens to earn interest.
- **Parameters**: `amount` - Amount of STX to deposit (in microSTX)
- **Returns**: `(ok uint)` - Deposited amount
- **Requirements**: Amount must be > 0

#### `(withdraw (amount uint))`
Withdraw deposited STX plus accrued interest.
- **Parameters**: `amount` - Amount to withdraw (in microSTX)
- **Returns**: `(ok uint)` - Withdrawn amount
- **Requirements**: Sufficient balance including interest

#### `(add-collateral (amount uint))`
Add collateral to enable borrowing.
- **Parameters**: `amount` - Collateral amount (in microSTX)
- **Returns**: `(ok uint)` - Added collateral amount

#### `(borrow (amount uint))`
Borrow STX against posted collateral.
- **Parameters**: `amount` - Borrow amount (in microSTX)
- **Returns**: `(ok uint)` - Loan ID
- **Requirements**: 150% collateralization ratio

#### `(repay (loan-id uint))`
Repay an outstanding loan with interest.
- **Parameters**: `loan-id` - ID of loan to repay
- **Returns**: `(ok uint)` - Total repayment amount

#### `(remove-collateral (amount uint))`
Remove excess collateral not backing loans.
- **Parameters**: `amount` - Collateral amount to remove
- **Returns**: `(ok uint)` - Removed amount
- **Requirements**: Must maintain minimum collateralization

### Governance Functions

#### `(create-proposal (title (string-ascii 50)) (description (string-ascii 200)) (parameter (string-ascii 20)) (new-value uint))`
Create a governance proposal to change protocol parameters.
- **Parameters**: 
  - `title` - Proposal title (max 50 chars)
  - `description` - Proposal description (max 200 chars)
  - `parameter` - Parameter to change ("interest-rate", "liquidation-threshold", "protocol-fee", "proposal-threshold")
  - `new-value` - New parameter value
- **Returns**: `(ok uint)` - Proposal ID
- **Requirements**: Minimum governance power threshold

#### `(vote (proposal-id uint) (support bool))`
Vote on an active governance proposal.
- **Parameters**: 
  - `proposal-id` - ID of proposal to vote on
  - `support` - true for yes, false for no
- **Returns**: `(ok bool)` - Vote recorded
- **Requirements**: Active proposal, no duplicate votes

#### `(execute-proposal (proposal-id uint))`
Execute a passed governance proposal.
- **Parameters**: `proposal-id` - ID of proposal to execute
- **Returns**: `(ok bool)` - Execution success
- **Requirements**: Proposal passed and voting period ended

### Read-Only Functions

#### `(get-user-balance (user principal))`
Get user's deposit balance including interest.

#### `(get-user-debt (user principal))`
Get user's outstanding borrowed amount.

#### `(get-user-collateral (user principal))`
Get user's posted collateral amount.

#### `(get-loan (loan-id uint))`
Get detailed information about a specific loan.

#### `(get-proposal (proposal-id uint))`
Get details about a governance proposal.

#### `(get-governance-power (user principal))`
Get user's voting power in governance.

#### `(get-protocol-stats)`
Get current protocol statistics and parameters.

## Usage Examples

### Basic Lending Operations

```clarity
;; Deposit 10 STX to start earning interest
(contract-call? .DemoLend deposit u10000000)

;; Add 15 STX as collateral for borrowing
(contract-call? .DemoLend add-collateral u15000000)

;; Borrow 6 STX against collateral (150% ratio = 10 STX max)
(contract-call? .DemoLend borrow u6000000)

;; Repay the loan with interest
(contract-call? .DemoLend repay u1)

;; Withdraw original deposit plus earned interest
(contract-call? .DemoLend withdraw u10100000)
```

### Governance Participation

```clarity
;; Create proposal to change interest rate to 4%
(contract-call? .DemoLend create-proposal 
  "Lower Interest Rate"
  "Reduce base interest rate to attract more borrowers"
  "interest-rate"
  u400)

;; Vote in favor of proposal #1
(contract-call? .DemoLend vote u1 true)

;; Execute proposal after voting period ends
(contract-call? .DemoLend execute-proposal u1)
```

## Deployment Guide

### Testnet Deployment

1. **Configure Clarinet**:
   ```bash
   clarinet deployments generate --testnet
   ```

2. **Deploy contract**:
   ```bash
   clarinet deployments apply --testnet
   ```

### Mainnet Deployment

1. **Prepare mainnet configuration**:
   ```bash
   clarinet deployments generate --mainnet
   ```

2. **Deploy to mainnet**:
   ```bash
   clarinet deployments apply --mainnet
   ```

3. **Verify deployment**:
   ```bash
   clarinet deployments check --mainnet
   ```

## Security Considerations

### 🔒 Security Features
- **Collateralization Requirements**: 150% minimum collateral ratio prevents undercollateralized loans
- **Interest Rate Validation**: All rates stored in basis points (1/100th of 1%)
- **Authorization Checks**: Only loan borrowers can repay their specific loans
- **Governance Thresholds**: Minimum voting power required for proposal creation
- **Duplicate Vote Prevention**: Users cannot vote twice on the same proposal

### ⚠️ Risk Factors
- **Smart Contract Risk**: Code should be audited before mainnet deployment
- **Liquidation Risk**: Monitor collateral ratios to avoid liquidation
- **Governance Risk**: Malicious proposals could harm the protocol
- **Interest Rate Risk**: Rates can change through governance proposals

### 🛡️ Best Practices
- **Test Thoroughly**: Use testnet for all operations before mainnet
- **Monitor Positions**: Keep collateral ratios well above liquidation threshold
- **Participate in Governance**: Vote on proposals to maintain protocol security
- **Verify Transactions**: Always check transaction details before signing

## Development

### Running Tests

```bash
# Run all tests
npm test

# Run tests with coverage
npm run test:report

# Watch mode for development
npm run test:watch
```

### Contract Structure

```
DemoLend_contract/
├── contracts/
│   └── DemoLend.clar          # Main contract file
├── tests/
│   └── DemoLend.test.ts       # Test suite
├── settings/
│   ├── Devnet.toml            # Development network config
│   ├── Testnet.toml           # Testnet config
│   └── Mainnet.toml           # Mainnet config
├── Clarinet.toml              # Project configuration
└── package.json               # Dependencies and scripts
```

## Contributing

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Write tests for your changes
4. Ensure all tests pass (`npm test`)
5. Commit your changes (`git commit -m 'Add amazing feature'`)
6. Push to the branch (`git push origin feature/amazing-feature`)
7. Open a Pull Request

## License

This project is licensed under the ISC License - see the [LICENSE](LICENSE) file for details.

## Support

For questions, issues, or contributions:
- Open an issue on GitHub
- Join our community discussions
- Review the documentation and examples above

---

**⚠️ Disclaimer**: This is experimental DeFi software. Use at your own risk. Always test on testnet first and never invest more than you can afford to lose.