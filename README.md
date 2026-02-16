# ClimaDeriv

A decentralized derivatives platform for tracking climate events, precipitation levels, and catastrophe risk premiums on the Stacks blockchain.

## Overview

ClimaDeriv enables the creation and settlement of climate-based derivative contracts using oracle-reported environmental data. The platform supports precipitation tracking, temperature monitoring, and catastrophe risk assessment, allowing users to hedge against climate-related risks through blockchain-based financial instruments.

## Features

- **Climate Derivative Contracts**: Create and trade derivatives based on climate events
- **Multi-Event Support**: Track precipitation, temperature, and catastrophe events
- **Oracle Integration**: Authorized oracles report verified climate data
- **Collateral Management**: Secure deposit and withdrawal system for user balances
- **Risk Premium Calculation**: Dynamic risk assessment based on location and event type
- **Automated Settlement**: Smart contract-based settlement using oracle-reported data
- **Platform Fee Structure**: Configurable fee system with basis point precision
- **Location-Based Tracking**: Support for geographic-specific climate derivatives

## Technical Specifications

- **Blockchain**: Stacks
- **Smart Contract Language**: Clarity v3
- **Testing Framework**: Vitest with Clarinet SDK
- **Platform Fee**: 1% (100 basis points) - configurable
- **Contract Status Types**: Active, Expired, Settled
- **Event Types**:
  - Precipitation (Type 1)
  - Temperature (Type 2)
  - Catastrophe (Type 3)

## Architecture

### Data Structures

#### Derivative Contracts
```clarity
{
  creator: principal,
  counterparty: (optional principal),
  event-type: uint,
  strike-value: uint,
  payout-amount: uint,
  premium: uint,
  collateral: uint,
  expiry-block: uint,
  status: uint,
  location-id: (string-ascii 50),
  created-at: uint
}
```

#### Climate Events
```clarity
{
  event-type: uint,
  measured-value: uint,
  location-id: (string-ascii 50),
  reported-by: principal,
  timestamp: uint
}
```

#### Risk Premiums
```clarity
{
  base-premium: uint,
  risk-multiplier: uint,
  last-updated: uint
}
```

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity smart contract development tool
- [Node.js](https://nodejs.org/) (v16 or higher)
- [npm](https://www.npmjs.com/) or [yarn](https://yarnpkg.com/)

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd ClimaDeriv
```

2. Navigate to the contract directory:
```bash
cd ClimaDeriv_contract
```

3. Install dependencies:
```bash
npm install
```

4. Run tests:
```bash
npm test
```

5. Run tests with coverage:
```bash
npm run test:report
```

6. Watch mode for development:
```bash
npm run test:watch
```

## Usage Examples

### Initialize the Contract

```clarity
(contract-call? .ClimaDeriv initialize)
```

### Deposit Collateral

```clarity
(contract-call? .ClimaDeriv deposit-collateral u1000000)
```

### Create a Precipitation Derivative

```clarity
(contract-call? .ClimaDeriv create-derivative
  u1                    ;; event-type: precipitation
  u100                  ;; strike-value: 100mm
  u500000               ;; payout-amount: 500,000 microSTX
  u50000                ;; premium: 50,000 microSTX
  u100000               ;; collateral: 100,000 microSTX
  u52560                ;; expiry-block: ~1 year
  "NYC-10001")          ;; location-id
```

### Accept a Derivative Contract

```clarity
(contract-call? .ClimaDeriv accept-derivative u0)
```

### Report Climate Event (Oracle Only)

```clarity
(contract-call? .ClimaDeriv report-climate-event
  u0                    ;; contract-id
  u125                  ;; measured-value: 125mm
  u1                    ;; event-type: precipitation
  "NYC-10001")          ;; location-id
```

### Settle a Contract

```clarity
(contract-call? .ClimaDeriv settle-contract u0)
```

### Query User Balance

```clarity
(contract-call? .ClimaDeriv get-user-balance tx-sender)
```

### Query Contract Details

```clarity
(contract-call? .ClimaDeriv get-derivative-contract u0)
```

## Contract Functions Documentation

### Administrative Functions

#### `initialize`
Initializes the contract and sets the deployer as an authorized oracle.
- **Access**: Contract owner only
- **Returns**: `(ok true)` on success

#### `add-oracle (oracle principal)`
Authorizes a new oracle to report climate data.
- **Parameters**:
  - `oracle`: Principal address to authorize
- **Access**: Contract owner only
- **Returns**: `(ok true)` on success

#### `remove-oracle (oracle principal)`
Removes oracle authorization.
- **Parameters**:
  - `oracle`: Principal address to deauthorize
- **Access**: Contract owner only
- **Returns**: `(ok true)` on success

### User Functions

#### `deposit-collateral (amount uint)`
Deposits collateral to user's balance for creating/accepting derivatives.
- **Parameters**:
  - `amount`: Amount to deposit (in microSTX)
- **Returns**: `(ok true)` on success

#### `withdraw-collateral (amount uint)`
Withdraws available collateral from user's balance.
- **Parameters**:
  - `amount`: Amount to withdraw (in microSTX)
- **Returns**: `(ok true)` on success
- **Error**: `err-insufficient-collateral` if balance is insufficient

#### `create-derivative`
Creates a new climate derivative contract.
- **Parameters**:
  - `event-type`: Event type (1=Precipitation, 2=Temperature, 3=Catastrophe)
  - `strike-value`: Threshold value for payout trigger
  - `payout-amount`: Amount paid to winner
  - `premium`: Cost for counterparty to accept
  - `collateral`: Creator's collateral requirement
  - `expiry-block`: Block height when contract expires
  - `location`: Geographic location identifier
- **Returns**: `(ok contract-id)` on success
- **Errors**:
  - `err-invalid-params` if parameters are invalid
  - `err-insufficient-collateral` if balance is too low

#### `accept-derivative (contract-id uint)`
Accepts an existing derivative contract as counterparty.
- **Parameters**:
  - `contract-id`: ID of the contract to accept
- **Returns**: `(ok true)` on success
- **Errors**:
  - `err-not-found` if contract doesn't exist
  - `err-already-exists` if contract already has counterparty
  - `err-insufficient-collateral` if balance is too low

### Oracle Functions

#### `update-risk-premium`
Updates risk premium parameters for a location and event type.
- **Parameters**:
  - `event-type`: Event type identifier
  - `location`: Location identifier
  - `base-premium`: Base premium amount
  - `risk-multiplier`: Risk multiplier factor
- **Access**: Authorized oracles only
- **Returns**: `(ok true)` on success

#### `report-climate-event`
Reports climate event data for a specific contract.
- **Parameters**:
  - `contract-id`: Contract identifier
  - `measured-value`: Measured climate value
  - `event-type`: Event type
  - `location`: Location identifier
- **Access**: Authorized oracles only
- **Returns**: `(ok true)` on success
- **Errors**:
  - `err-not-oracle` if caller is not authorized
  - `err-contract-not-expired` if reporting before expiry
  - `err-invalid-params` if event type or location mismatch

#### `settle-contract (contract-id uint)`
Settles a derivative contract based on reported oracle data.
- **Parameters**:
  - `contract-id`: Contract to settle
- **Returns**: `(ok {winner: principal, payout: uint})` on success
- **Errors**:
  - `err-not-found` if contract or event data not found
  - `err-contract-not-expired` if settling before expiry
  - `err-already-settled` if already settled

### Read-Only Functions

#### `is-authorized-oracle (address principal)`
Checks if an address is an authorized oracle.
- **Returns**: `(ok bool)`

#### `get-derivative-contract (contract-id uint)`
Retrieves derivative contract details.
- **Returns**: `(ok (optional contract-data))`

#### `get-climate-event (contract-id uint) (block uint)`
Retrieves climate event data for a contract at a specific block.
- **Returns**: `(ok (optional event-data))`

#### `get-settlement (contract-id uint)`
Retrieves settlement information for a contract.
- **Returns**: `(ok (optional settlement-data))`

#### `get-user-balance (user principal)`
Retrieves user's collateral balance.
- **Returns**: `(ok uint)`

#### `get-risk-premium (event-type uint) (location string-ascii)`
Retrieves risk premium data for a location and event type.
- **Returns**: `(ok (optional premium-data))`

#### `get-contract-nonce`
Retrieves the current contract nonce (next contract ID).
- **Returns**: `(ok uint)`

#### `get-platform-fee`
Retrieves the platform fee percentage in basis points.
- **Returns**: `(ok uint)`

## Deployment Guide

### Testnet Deployment

1. Configure your testnet settings in `ClimaDeriv_contract/settings/Testnet.toml`

2. Deploy using Clarinet:
```bash
cd ClimaDeriv_contract
clarinet deployments generate --testnet
clarinet deployments apply -p deployments/default.testnet-plan.yaml
```

3. Initialize the contract:
```clarity
(contract-call? .ClimaDeriv initialize)
```

### Mainnet Deployment

1. Configure mainnet settings in `ClimaDeriv_contract/settings/Mainnet.toml`

2. Generate deployment plan:
```bash
clarinet deployments generate --mainnet
```

3. Review the deployment plan carefully

4. Deploy:
```bash
clarinet deployments apply -p deployments/default.mainnet-plan.yaml
```

5. Initialize and configure oracles immediately after deployment

### Post-Deployment Steps

1. Add authorized oracles:
```clarity
(contract-call? .ClimaDeriv add-oracle 'SP...)
```

2. Set initial risk premiums for key locations:
```clarity
(contract-call? .ClimaDeriv update-risk-premium
  u1 "location-id" u10000 u150)
```

3. Verify contract deployment:
```clarity
(contract-call? .ClimaDeriv get-platform-fee)
(contract-call? .ClimaDeriv get-contract-nonce)
```

## Security Considerations

### Access Control
- **Owner Functions**: Only contract deployer can manage oracles
- **Oracle Functions**: Only authorized oracles can report events and update risk premiums
- **User Functions**: Standard authentication via `tx-sender`

### Financial Security
- **Collateral Requirements**: Users must deposit collateral before creating or accepting contracts
- **Balance Isolation**: User balances are tracked separately and cannot be manipulated by others
- **Settlement Integrity**: Contracts can only be settled once, based on oracle-verified data
- **Premium Protection**: Counterparties must have sufficient balance to accept contracts

### Data Integrity
- **Oracle Authorization**: Multi-oracle support prevents single points of failure
- **Event Validation**: Oracle reports must match contract parameters (event type, location)
- **Expiry Enforcement**: Events can only be reported after contract expiry
- **Immutable Settlements**: Settlement records are permanent and cannot be altered

### Known Limitations
- **Oracle Trust**: System relies on honest oracle reporting
- **Block Time Dependency**: Contract expiry based on block height, not wall-clock time
- **No Partial Settlement**: Contracts settle on binary win/loss basis
- **Single Event Resolution**: Each contract resolves based on a single oracle report

### Best Practices

1. **Oracle Management**:
   - Use multiple independent oracles for critical events
   - Regularly audit oracle performance and accuracy
   - Implement oracle rotation policies

2. **Risk Management**:
   - Set appropriate collateral requirements relative to payout amounts
   - Adjust risk premiums based on historical event data
   - Monitor contract exposure by location and event type

3. **User Protection**:
   - Validate all input parameters before contract creation
   - Ensure users understand derivative mechanics before participation
   - Maintain adequate liquidity for settlements

4. **Operational Security**:
   - Keep oracle private keys secure and separate
   - Implement monitoring for unusual contract patterns
   - Regular security audits recommended before mainnet deployment

## Error Codes

- `u100`: `err-owner-only` - Function restricted to contract owner
- `u101`: `err-not-found` - Requested resource not found
- `u102`: `err-already-exists` - Resource already exists
- `u103`: `err-invalid-params` - Invalid function parameters
- `u104`: `err-unauthorized` - Caller not authorized
- `u105`: `err-contract-expired` - Contract has expired
- `u106`: `err-contract-not-expired` - Contract not yet expired
- `u107`: `err-insufficient-collateral` - Insufficient collateral balance
- `u108`: `err-already-settled` - Contract already settled
- `u109`: `err-not-oracle` - Caller is not an authorized oracle

## Development

### Project Structure

```
ClimaDeriv/
├── README.md
└── ClimaDeriv_contract/
    ├── Clarinet.toml
    ├── package.json
    ├── tsconfig.json
    ├── vitest.config.js
    ├── contracts/
    │   └── ClimaDeriv.clar
    ├── settings/
    │   ├── Devnet.toml
    │   ├── Testnet.toml
    │   └── Mainnet.toml
    └── tests/
        └── ClimaDeriv.test.ts
```

### Running Tests

```bash
# Run all tests
npm test

# Run with coverage and cost analysis
npm run test:report

# Watch mode for continuous testing
npm run test:watch
```

### Contributing

1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass
5. Submit a pull request

## License

ISC

## Support

For issues, questions, or contributions, please open an issue on the project repository.

## Version History

- **v1.0.0**: Initial release with core derivative functionality
  - Climate event tracking (precipitation, temperature, catastrophe)
  - Oracle integration and authorization
  - Collateral management system
  - Automated settlement mechanism
  - Risk premium calculation
