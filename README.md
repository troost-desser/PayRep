# PayRep

An on-chain protocol that mints reputation scores for payment processing addresses, leveraging oracle data to assess service reliability on the Stacks blockchain.

## Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Technical Specifications](#technical-specifications)
- [Installation](#installation)
- [Usage Examples](#usage-examples)
- [Contract Functions](#contract-functions)
- [Deployment Guide](#deployment-guide)
- [Security Notes](#security-notes)
- [License](#license)

## Overview

PayRep is a decentralized reputation scoring system designed for payment processors operating on the Stacks blockchain. The protocol enables payment processors to register, build, and maintain verifiable on-chain reputation scores based on their transaction history and service reliability. Authorized oracles submit performance data that influences reputation scores, creating a transparent and trustworthy ecosystem for payment processing services.

## Features

### Core Capabilities

- **Processor Registration**: Payment processors can self-register to begin building reputation
- **Oracle-Based Scoring**: Authorized oracles submit transaction data and reputation updates
- **Reputation Tiers**: Automatic badge assignment based on score thresholds (Platinum, Gold, Silver, Bronze, Unranked)
- **Score History Tracking**: Complete audit trail of all score changes with timestamps and reasons
- **Cooldown Protection**: 24-hour cooldown between score updates to prevent manipulation
- **Score Locking**: Administrative ability to lock scores during dispute resolution
- **Success Rate Calculation**: On-chain calculation of processor transaction success rates

### Reputation Tier System

| Tier | Score Range | Description |
|------|-------------|-------------|
| Platinum | 900-1000 | Exceptional reliability |
| Gold | 750-899 | High reliability |
| Silver | 500-749 | Standard reliability |
| Bronze | 250-499 | Developing reliability |
| Unranked | 0-249 | New or poor performance |

## Technical Specifications

| Specification | Value |
|--------------|-------|
| Blockchain | Stacks |
| Language | Clarity |
| Version | 1.0.0 |
| Min Score | 0 |
| Max Score | 1000 |
| Initial Score | 500 |
| Update Cooldown | 144 blocks (~24 hours) |
| Score Lock Period | 1008 blocks (~7 days) |
| Default Oracle Fee | 100,000 microSTX (0.1 STX) |

### Data Structures

**Processor Reputation Data**:
- `score`: Current reputation score (0-1000)
- `total-transactions`: Cumulative transactions processed
- `successful-transactions`: Successfully completed transactions
- `last-update-block`: Block height of last score update
- `registration-block`: Block height when processor registered
- `is-active`: Active status flag
- `locked-until`: Block height until score is locked

**Score History Entry**:
- `old-score`: Previous score value
- `new-score`: Updated score value
- `oracle`: Oracle that submitted the update
- `block-height`: Block when update occurred
- `reason`: Description of score change (max 64 ASCII characters)

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) (v1.0.0 or higher)
- [Node.js](https://nodejs.org/) (v16 or higher)
- [npm](https://www.npmjs.com/) or [yarn](https://yarnpkg.com/)

### Setup

1. Clone the repository:

```bash
git clone https://github.com/your-org/PayRep.git
cd PayRep
```

2. Install dependencies:

```bash
cd PayRep_contract
npm install
```

3. Run tests:

```bash
clarinet test
```

4. Start the Clarinet console for local development:

```bash
clarinet console
```

## Usage Examples

### Register as a Payment Processor

```clarity
;; Any address can register as a payment processor
(contract-call? .PayRep register-processor)
;; Returns: (ok u500) - initial score of 500
```

### Check Processor Reputation

```clarity
;; Get full reputation data for a processor
(contract-call? .PayRep get-processor-reputation 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)

;; Get only the score
(contract-call? .PayRep get-score 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)

;; Get processor badge/tier
(contract-call? .PayRep get-processor-badge 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

### Oracle Score Update (Authorized Oracles Only)

```clarity
;; Submit a score update for a processor
(contract-call? .PayRep submit-score-update
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7  ;; processor address
    u750                                          ;; new score
    u100                                          ;; transactions processed
    u95                                           ;; successful transactions
    "monthly-performance-review"                  ;; reason
)
```

### Administrative Functions

```clarity
;; Add an authorized oracle (owner only)
(contract-call? .PayRep add-oracle 'SP3FBR2AGK5H9QBDH3EEN6DF8EK8JY7RX8QJ5SVTE)

;; Remove an authorized oracle (owner only)
(contract-call? .PayRep remove-oracle 'SP3FBR2AGK5H9QBDH3EEN6DF8EK8JY7RX8QJ5SVTE)

;; Lock a processor's score during dispute (owner only)
(contract-call? .PayRep lock-score 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7 u1008)

;; Transfer contract ownership
(contract-call? .PayRep transfer-ownership 'SP3NEW_OWNER_ADDRESS)
```

## Contract Functions

### Public Functions

| Function | Parameters | Description |
|----------|------------|-------------|
| `register-processor` | None | Register caller as a payment processor with initial score of 500 |
| `deactivate-processor` | `processor: principal` | Deactivate a processor (self or admin) |
| `reactivate-processor` | `processor: principal` | Reactivate a processor (admin only) |
| `submit-score-update` | `processor: principal, new-score: uint, transactions-processed: uint, successful-count: uint, reason: string-ascii` | Submit oracle score update |
| `add-oracle` | `oracle: principal` | Add authorized oracle (admin only) |
| `remove-oracle` | `oracle: principal` | Remove authorized oracle (admin only) |
| `set-oracle-fee` | `new-fee: uint` | Update oracle fee (admin only) |
| `lock-score` | `processor: principal, lock-blocks: uint` | Lock processor score (admin only) |
| `transfer-ownership` | `new-owner: principal` | Transfer contract ownership |

### Read-Only Functions

| Function | Parameters | Returns |
|----------|------------|---------|
| `get-processor-reputation` | `processor: principal` | Full reputation data or none |
| `get-score` | `processor: principal` | Score value or none |
| `get-processor-badge` | `processor: principal` | Badge/tier data or none |
| `get-score-history` | `processor: principal, update-id: uint` | Historical score entry |
| `get-update-count` | `processor: principal` | Number of score updates |
| `is-oracle-authorized` | `oracle: principal` | Boolean authorization status |
| `get-oracle-fee` | None | Current oracle fee in microSTX |
| `get-total-processors` | None | Total registered processor count |
| `get-contract-owner` | None | Contract owner principal |
| `is-processor-active` | `processor: principal` | Boolean active status |
| `get-success-rate` | `processor: principal` | Success rate (percentage * 100) |
| `can-update-score` | `processor: principal` | Boolean update eligibility |
| `get-tier-thresholds` | None | Tier threshold values |

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | `ERR-NOT-AUTHORIZED` | Caller lacks authorization |
| u101 | `ERR-ALREADY-REGISTERED` | Processor already registered |
| u102 | `ERR-NOT-REGISTERED` | Processor not found |
| u103 | `ERR-INVALID-SCORE` | Score outside valid range (0-1000) |
| u104 | `ERR-ORACLE-NOT-AUTHORIZED` | Oracle not authorized |
| u105 | `ERR-INVALID-PROCESSOR` | Invalid processor address |
| u106 | `ERR-COOLDOWN-ACTIVE` | Update cooldown period active |
| u107 | `ERR-SCORE-LOCKED` | Score is currently locked |

## Deployment Guide

### Testnet Deployment

1. Configure your Clarinet.toml with testnet settings:

```toml
[project]
name = "PayRep"

[contracts.PayRep]
path = "contracts/PayRep.clar"
```

2. Deploy to testnet using Clarinet:

```bash
clarinet deployments apply -p deployments/testnet.yaml
```

3. After deployment, add authorized oracles:

```bash
clarinet console
>> (contract-call? .PayRep add-oracle 'ST_ORACLE_ADDRESS)
```

### Mainnet Deployment

1. Ensure thorough testing on testnet
2. Conduct a security audit
3. Prepare deployment configuration for mainnet
4. Deploy using Clarinet or Stacks CLI with mainnet credentials
5. Verify contract deployment on Stacks Explorer
6. Initialize authorized oracles
7. Monitor initial operations closely

### Post-Deployment Checklist

- [ ] Verify contract owner is correct
- [ ] Add all required authorized oracles
- [ ] Set appropriate oracle fee
- [ ] Test processor registration
- [ ] Test oracle score submission
- [ ] Verify tier calculations work correctly

## Security Notes

### Access Control

- **Contract Owner**: Has exclusive rights to add/remove oracles, lock scores, reactivate processors, transfer ownership, and set fees
- **Authorized Oracles**: Can submit score updates for registered processors
- **Processors**: Can self-register and deactivate their own accounts
- **Public**: Can read all reputation data

### Security Measures

1. **Cooldown Period**: 24-hour (~144 blocks) cooldown between score updates prevents rapid manipulation
2. **Score Locking**: Administrators can lock scores during dispute resolution
3. **Score Boundaries**: Scores are enforced within 0-1000 range
4. **Oracle Authorization**: Only whitelisted oracles can submit score updates
5. **Audit Trail**: Complete history of all score changes with oracle identity and reasoning

### Best Practices

- Regularly audit authorized oracle list
- Monitor score update patterns for anomalies
- Use multi-signature for contract ownership when possible
- Implement off-chain monitoring for suspicious activity
- Keep oracle private keys secure and rotate periodically

### Known Considerations

- The contract owner has significant privileges; consider using a multi-sig or DAO for governance
- Oracle data is trusted; ensure oracle operators are vetted and reliable
- Score locking is a powerful feature; establish clear policies for its use
- Historical data grows indefinitely; consider off-chain archival strategies

## License

This project is licensed under the MIT License - see the LICENSE file for details.

---

Built for the Stacks ecosystem. For questions or contributions, please open an issue or pull request.
