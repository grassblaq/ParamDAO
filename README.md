# ParamDAO

A decentralized governance protocol for dynamic parameter adjustment in DeFi primitives on the Stacks blockchain. ParamDAO enables stakeholders to propose, vote on, and execute parameter changes through a secure, time-locked governance system.

## Overview

ParamDAO provides a transparent and democratic mechanism for managing critical DeFi protocol parameters. Through token-weighted voting and enforced execution delays, the protocol ensures that parameter changes are deliberate, secure, and reflect the will of the community.

## Features

- **Dynamic Parameter Management**: Store and update protocol parameters for multiple DeFi protocols from a single governance layer
- **Proposal-Based Governance**: Community-driven proposals for parameter changes with full transparency
- **Weighted Voting System**: Voting power based on staked tokens to ensure aligned incentives
- **Time-Locked Execution**: Built-in execution delay (timelock) to protect against malicious proposals
- **Quorum Requirements**: Minimum vote thresholds to ensure sufficient participation
- **Vote Tracking**: Comprehensive tracking of all votes and proposal states
- **Protocol Safety Controls**: Emergency pause functionality for protocol security
- **Read-Only Query Functions**: Easy access to parameters, proposals, and voting data

## Technical Specifications

### Blockchain
- **Network**: Stacks
- **Language**: Clarity
- **Clarity Version**: 3
- **Contract Name**: ParamDAO

### Governance Parameters

| Parameter | Value | Description |
|-----------|-------|-------------|
| Voting Period | 1440 blocks | ~10 days (assuming 10-minute blocks) |
| Execution Delay | 144 blocks | ~1 day timelock after voting ends |
| Quorum Threshold | 100 votes | Minimum voting power required for proposal validity |

### Data Structures

#### Protocol Parameters
Stores DeFi protocol parameter values with metadata:
- Protocol ID and parameter name (composite key)
- Current value
- Last updated block height
- Updated by (principal)

#### Proposals
Tracks governance proposals for parameter changes:
- Proposal ID (auto-incrementing)
- Proposer address
- Target protocol and parameter
- Current and proposed values
- Vote counts (for/against)
- Voting period (start/end blocks)
- Execution status

#### Voting Power
Maps user addresses to their governance token stake:
- User principal
- Voting power (staked amount)

#### Vote Records
Tracks individual votes on proposals:
- Proposal ID and voter address
- Vote direction (for/against)
- Vote weight (voting power at time of vote)

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v1.0.0 or higher
- [Node.js](https://nodejs.org/) v16.0.0 or higher (for testing)
- [Stacks CLI](https://docs.stacks.co/docs/command-line-interface) (for deployment)

### Setup

1. Clone the repository:
```bash
git clone https://github.com/yourusername/ParamDAO.git
cd ParamDAO
```

2. Navigate to the contract directory:
```bash
cd ParamDAO_contract
```

3. Install dependencies:
```bash
npm install
```

4. Verify installation:
```bash
clarinet check
```

## Usage Examples

### Initialize a Protocol Parameter

Only the contract owner can initialize parameters:

```clarity
(contract-call? .ParamDAO set-protocol-parameter
    "defi-protocol-1"
    "interest-rate"
    u500)  ;; 5.00% (basis points)
```

### Stake Tokens for Voting Power

Users must stake tokens to participate in governance:

```clarity
(contract-call? .ParamDAO stake-for-voting u1000)
```

### Create a Proposal

Any user with voting power can create a proposal:

```clarity
(contract-call? .ParamDAO create-proposal
    "defi-protocol-1"
    "interest-rate"
    u750)  ;; Propose change to 7.50%
```

### Vote on a Proposal

Vote with your staked voting power:

```clarity
;; Vote in favor
(contract-call? .ParamDAO vote-on-proposal u1 true)

;; Vote against
(contract-call? .ParamDAO vote-on-proposal u1 false)
```

### Execute a Passed Proposal

After the voting period and timelock have passed:

```clarity
(contract-call? .ParamDAO execute-proposal u1)
```

### Query Parameter Values

Read current parameter values:

```clarity
(contract-call? .ParamDAO get-parameter
    "defi-protocol-1"
    "interest-rate")
```

### Check Proposal Status

Query the current state of a proposal:

```clarity
(contract-call? .ParamDAO check-proposal-status u1)
```

### Unstake Tokens

Reduce voting power and unstake tokens:

```clarity
(contract-call? .ParamDAO unstake u500)
```

## Contract Functions Documentation

### Public Functions

#### set-protocol-parameter
```clarity
(set-protocol-parameter (protocol-id (string-ascii 50))
                        (param-name (string-ascii 50))
                        (value uint))
```
**Description**: Initialize or update a protocol parameter (owner only)
**Returns**: `(response bool uint)`
**Errors**: `err-owner-only (u100)`

#### stake-for-voting
```clarity
(stake-for-voting (amount uint))
```
**Description**: Stake tokens to gain voting power
**Returns**: `(response bool uint)`
**Errors**: None

#### unstake
```clarity
(unstake (amount uint))
```
**Description**: Unstake tokens and reduce voting power
**Returns**: `(response bool uint)`
**Errors**: `err-invalid-parameter (u107)`

#### create-proposal
```clarity
(create-proposal (protocol-id (string-ascii 50))
                 (param-name (string-ascii 50))
                 (proposed-value uint))
```
**Description**: Create a new parameter change proposal
**Returns**: `(response uint uint)` - Returns proposal ID
**Errors**:
- `err-unauthorized (u108)` - Protocol inactive or no voting power
- `err-not-found (u101)` - Parameter does not exist

#### vote-on-proposal
```clarity
(vote-on-proposal (proposal-id uint) (vote-for bool))
```
**Description**: Vote on an active proposal
**Returns**: `(response bool uint)`
**Errors**:
- `err-not-found (u101)` - Proposal does not exist
- `err-already-voted (u102)` - User has already voted
- `err-unauthorized (u108)` - No voting power
- `err-proposal-expired (u103)` - Voting period ended

#### execute-proposal
```clarity
(execute-proposal (proposal-id uint))
```
**Description**: Execute a passed proposal after timelock
**Returns**: `(response bool uint)`
**Errors**:
- `err-not-found (u101)` - Proposal does not exist
- `err-already-executed (u105)` - Already executed
- `err-proposal-not-passed (u104)` - Did not pass or meet quorum
- `err-not-ready (u106)` - Timelock not satisfied

#### set-protocol-active
```clarity
(set-protocol-active (active bool))
```
**Description**: Pause or unpause the protocol (owner only)
**Returns**: `(response bool uint)`
**Errors**: `err-owner-only (u100)`

### Read-Only Functions

#### get-parameter
```clarity
(get-parameter (protocol-id (string-ascii 50))
               (param-name (string-ascii 50)))
```
**Description**: Get a protocol parameter value and metadata
**Returns**: `(optional { value: uint, last-updated: uint, updated-by: principal })`

#### get-proposal
```clarity
(get-proposal (proposal-id uint))
```
**Description**: Get complete proposal details
**Returns**: `(optional { ... })` - Full proposal data structure

#### get-voting-power
```clarity
(get-voting-power (user principal))
```
**Description**: Get a user's current voting power
**Returns**: `uint` - Voting power amount

#### get-user-vote
```clarity
(get-user-vote (proposal-id uint) (user principal))
```
**Description**: Check if and how a user voted on a proposal
**Returns**: `(optional { vote: bool, weight: uint })`

#### get-proposal-count
```clarity
(get-proposal-count)
```
**Description**: Get the total number of proposals created
**Returns**: `(response uint uint)`

#### is-protocol-active
```clarity
(is-protocol-active)
```
**Description**: Check if the protocol is active
**Returns**: `(response bool uint)`

#### check-proposal-status
```clarity
(check-proposal-status (proposal-id uint))
```
**Description**: Get detailed status of a proposal's voting state
**Returns**: `(response { quorum-met: bool, vote-passed: bool, voting-ended: bool, timelock-passed: bool, can-execute: bool } uint)`

## Deployment Guide

### Testnet Deployment

1. Configure your testnet settings in `settings/Testnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deploy --testnet
```

3. Initialize protocol parameters:
```bash
clarinet run --testnet initialize-params.ts
```

### Mainnet Deployment

1. Review and audit the contract code thoroughly

2. Configure mainnet settings in `settings/Mainnet.toml`

3. Deploy to mainnet:
```bash
clarinet deploy --mainnet
```

4. Verify contract deployment:
```bash
stacks-cli contract-info <contract-address>.ParamDAO
```

5. Initialize critical parameters immediately after deployment

### Post-Deployment Checklist

- [ ] Verify contract deployment on block explorer
- [ ] Initialize all required protocol parameters
- [ ] Test parameter reading functionality
- [ ] Create and test a sample proposal on testnet
- [ ] Document deployed contract addresses
- [ ] Set up monitoring for governance activities
- [ ] Communicate deployment to community

## Security Notes

### Audit Recommendations

This contract should undergo a professional security audit before mainnet deployment. Key areas to review:

- Access control mechanisms
- Proposal execution logic
- Vote counting and weight calculations
- Timelock enforcement
- Integer overflow/underflow protections
- Reentrancy vulnerabilities

### Known Considerations

1. **Voting Power Manipulation**: Users can stake tokens just before voting and unstake immediately after. Consider implementing lock-up periods.

2. **Proposal Spam**: Any user with voting power can create proposals. Consider implementing a minimum threshold or proposal fee.

3. **Parameter Bounds**: The contract does not enforce minimum/maximum bounds on parameter values. External validation is recommended.

4. **Single Contract Owner**: The contract owner has privileged access. Consider implementing multi-sig or transitioning to decentralized ownership.

5. **No Delegation**: Users cannot delegate voting power. This feature may be needed for larger governance systems.

6. **Snapshot Timing**: Voting power is checked at vote time, not proposal creation. This could allow vote buying.

### Best Practices

- Always verify proposal details before voting
- Wait for the full timelock period before executing proposals
- Monitor governance activity through the read-only functions
- Use multi-signature wallets for contract ownership
- Implement parameter bounds at the application layer
- Test all proposals thoroughly on testnet first
- Keep voting power distributed across multiple stakeholders
- Document all parameter changes and their rationale

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | err-owner-only | Action requires contract owner privileges |
| u101 | err-not-found | Proposal or parameter not found |
| u102 | err-already-voted | User has already voted on this proposal |
| u103 | err-proposal-expired | Voting period has ended |
| u104 | err-proposal-not-passed | Proposal did not pass or meet quorum |
| u105 | err-already-executed | Proposal has already been executed |
| u106 | err-not-ready | Timelock period not yet satisfied |
| u107 | err-invalid-parameter | Invalid parameter value provided |
| u108 | err-unauthorized | User lacks required permissions or voting power |

## Development

### Running Tests

```bash
clarinet test
```

### Local Console

```bash
clarinet console
```

### Check Contract Syntax

```bash
clarinet check
```

## Contributing

Contributions are welcome. Please follow these guidelines:

1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass
5. Submit a pull request with a clear description

## License

This project is available for use under standard open-source licensing terms. Review the LICENSE file for details.

## Contact

For questions, issues, or proposals related to ParamDAO:

- Open an issue on GitHub
- Join the community discussion forum
- Review documentation at the project wiki

## Disclaimer

This software is provided as-is without warranty. Users are responsible for conducting their own security audits and due diligence before deploying or interacting with this contract on mainnet. DeFi protocols involve financial risk, and governance systems can be subject to attack or manipulation.
