# RefChain

Public referendum infrastructure with oracle-verified eligibility and on-chain ballot measure execution

## Overview

RefChain is a decentralized referendum system built on the Stacks blockchain using Clarity smart contracts. It enables the creation and management of public referendums with oracle-based voter eligibility verification and automatic on-chain execution of approved ballot measures. The system ensures transparent, verifiable, and tamper-proof voting processes for decentralized governance.

## Features

- **Decentralized Referendum Creation**: Anyone can propose referendums with customizable parameters including voting periods and quorum thresholds
- **Oracle-Verified Eligibility**: Integration with authorized oracle services to verify voter eligibility before participation
- **Batch Voter Verification**: Efficient verification of up to 100 voters simultaneously to reduce transaction overhead
- **Transparent Voting**: All votes are recorded on-chain with immutable timestamps
- **Automated Lifecycle Management**: Referendums progress through defined states from pending to execution
- **Quorum-Based Approval**: Configurable threshold requirements (1-100%) for referendum passage
- **On-Chain Execution**: Approved referendums can automatically execute predefined payloads
- **Vote Prevention**: Built-in safeguards prevent double voting and unauthorized participation
- **Oracle Management**: Administrative controls for adding and removing authorized oracle verifiers

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity 3
- **Contract Version**: 1.0.0
- **Maximum Title Length**: 256 ASCII characters
- **Maximum Description Length**: 1024 ASCII characters
- **Maximum Execution Payload**: 1024 bytes
- **Batch Verification Limit**: 100 voters per transaction

### Referendum States

The contract implements a state machine with the following statuses:

- `pending` (0): Referendum created but voting has not started
- `active` (1): Voting period is open and votes can be cast
- `closed` (2): Voting ended and quorum threshold met
- `executed` (3): Approved referendum payload has been executed
- `rejected` (4): Voting ended but quorum threshold not met

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development environment
- Node.js (v16 or higher)
- Git

### Setup

1. Clone the repository:
```bash
git clone https://github.com/yourusername/RefChain.git
cd RefChain
```

2. Navigate to the contract directory:
```bash
cd RefChain_contract
```

3. Install dependencies:
```bash
npm install
```

4. Verify the contract compiles:
```bash
clarinet check
```

5. Run tests (if available):
```bash
clarinet test
```

## Usage Examples

### Creating a Referendum

```clarity
;; Create a referendum with 30-day voting period
(contract-call? .RefChain create-referendum
  "Increase Block Rewards"
  "Proposal to increase mining rewards by 10% to improve network security"
  u144000  ;; start-block (approximately 1000 blocks from now)
  u288000  ;; end-block (approximately 30 days of voting)
  u60      ;; quorum-threshold (60% yes votes required)
  (some 0x1234...)  ;; execution-payload (optional)
)
```

### Oracle Verification

```clarity
;; Oracle verifies a voter's eligibility
(contract-call? .RefChain verify-voter-eligibility
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM
  u0  ;; referendum-id
  true  ;; eligible
)

;; Batch verify multiple voters
(contract-call? .RefChain batch-verify-voters
  (list
    { voter: 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM, referendum-id: u0, eligible: true }
    { voter: 'ST2CY5V39NHDPWSXMW9QDT3HC3GD6Q6XX4CFRK9AG, referendum-id: u0, eligible: true }
  )
)
```

### Casting a Vote

```clarity
;; Vote yes on referendum 0
(contract-call? .RefChain cast-vote u0 true)

;; Vote no on referendum 0
(contract-call? .RefChain cast-vote u0 false)
```

### Referendum Lifecycle Management

```clarity
;; Activate a pending referendum when start-block is reached
(contract-call? .RefChain activate-referendum u0)

;; Close referendum after end-block
(contract-call? .RefChain close-referendum u0)

;; Execute approved referendum
(contract-call? .RefChain execute-referendum u0)
```

### Querying Referendum Data

```clarity
;; Get referendum details
(contract-call? .RefChain get-referendum u0)

;; Get referendum results
(contract-call? .RefChain get-referendum-results u0)

;; Check voter eligibility
(contract-call? .RefChain get-voter-eligibility 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM u0)

;; Get a specific vote
(contract-call? .RefChain get-vote 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM u0)

;; Get total referendum count
(contract-call? .RefChain get-referendum-count)
```

## Contract Functions Documentation

### Public Functions

#### `create-referendum`
Creates a new referendum proposal.

**Parameters:**
- `title` (string-ascii 256): Referendum title
- `description` (string-ascii 1024): Detailed description
- `start-block` (uint): Block height when voting begins
- `end-block` (uint): Block height when voting ends
- `quorum-threshold` (uint): Percentage of yes votes required (1-100)
- `execution-payload` (optional buff 1024): Optional payload for execution

**Returns:** `(response uint uint)` - Referendum ID on success

**Errors:**
- `err-invalid-params` (104): Invalid parameters provided

---

#### `verify-voter-eligibility`
Oracle function to verify if a voter is eligible for a referendum.

**Parameters:**
- `voter` (principal): Address of the voter
- `referendum-id` (uint): ID of the referendum
- `eligible` (bool): Eligibility status

**Returns:** `(response bool uint)`

**Errors:**
- `err-not-oracle` (109): Caller is not an authorized oracle
- `err-not-found` (101): Referendum does not exist

---

#### `batch-verify-voters`
Efficiently verify multiple voters in a single transaction.

**Parameters:**
- `voters` (list 100): List of voter verification records

**Returns:** `(response (list 100 bool) uint)`

**Errors:**
- `err-not-oracle` (109): Caller is not an authorized oracle

---

#### `cast-vote`
Cast a vote on an active referendum.

**Parameters:**
- `referendum-id` (uint): ID of the referendum
- `vote-yes` (bool): True for yes, false for no

**Returns:** `(response bool uint)`

**Errors:**
- `err-not-found` (101): Referendum does not exist
- `err-not-eligible` (106): Voter not eligible
- `err-already-voted` (105): Voter has already voted
- `err-referendum-closed` (107): Referendum not in active state

---

#### `activate-referendum`
Activate a pending referendum when start-block is reached.

**Parameters:**
- `referendum-id` (uint): ID of the referendum

**Returns:** `(response bool uint)`

**Errors:**
- `err-not-found` (101): Referendum does not exist
- `err-invalid-params` (104): Invalid state or timing

---

#### `close-referendum`
Close an active referendum after end-block and determine if it passed.

**Parameters:**
- `referendum-id` (uint): ID of the referendum

**Returns:** `(response { passed: bool, total-votes: uint, yes-votes: uint } uint)`

**Errors:**
- `err-not-found` (101): Referendum does not exist
- `err-referendum-active` (108): Invalid referendum state
- `err-invalid-params` (104): End block not reached

---

#### `execute-referendum`
Execute an approved referendum with its payload.

**Parameters:**
- `referendum-id` (uint): ID of the referendum

**Returns:** `(response bool uint)`

**Errors:**
- `err-not-found` (101): Referendum does not exist
- `err-invalid-params` (104): Referendum not approved or no payload

---

#### `add-oracle`
Admin function to authorize an oracle verifier.

**Parameters:**
- `oracle` (principal): Address of the oracle to authorize

**Returns:** `(response bool uint)`

**Errors:**
- `err-owner-only` (100): Caller is not contract owner

---

#### `remove-oracle`
Admin function to remove oracle authorization.

**Parameters:**
- `oracle` (principal): Address of the oracle to deauthorize

**Returns:** `(response bool uint)`

**Errors:**
- `err-owner-only` (100): Caller is not contract owner

---

### Read-Only Functions

#### `get-referendum`
Retrieve complete referendum details.

**Parameters:**
- `referendum-id` (uint): ID of the referendum

**Returns:** `(response (optional referendum-data) uint)`

---

#### `get-voter-eligibility`
Check if a voter is eligible for a referendum.

**Parameters:**
- `voter` (principal): Voter address
- `referendum-id` (uint): Referendum ID

**Returns:** `(response (optional { eligible: bool, verified-at: uint }) uint)`

---

#### `get-vote`
Retrieve a voter's vote record.

**Parameters:**
- `voter` (principal): Voter address
- `referendum-id` (uint): Referendum ID

**Returns:** `(response (optional { vote: bool, voted-at: uint }) uint)`

---

#### `is-authorized-oracle`
Check if an address is an authorized oracle.

**Parameters:**
- `oracle` (principal): Oracle address

**Returns:** `(response bool uint)`

---

#### `get-referendum-count`
Get the total number of referendums created.

**Returns:** `(response uint uint)`

---

#### `get-referendum-results`
Get detailed results and statistics for a referendum.

**Parameters:**
- `referendum-id` (uint): Referendum ID

**Returns:** `(response { yes-votes: uint, no-votes: uint, total-votes: uint, yes-percentage: uint, quorum-met: bool, status: uint } uint)`

## Deployment Guide

### Testnet Deployment

1. Configure your testnet settings in `RefChain_contract/settings/Testnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

3. Note the deployed contract address from the output

### Mainnet Deployment

1. Review and update `RefChain_contract/settings/Mainnet.toml`

2. Ensure you have sufficient STX for deployment fees

3. Deploy to mainnet:
```bash
clarinet deployments generate --mainnet
clarinet deployments apply --mainnet
```

4. Verify the contract on Stacks Explorer

### Post-Deployment Configuration

1. Add authorized oracles:
```clarity
(contract-call? .RefChain add-oracle 'ST...)
```

2. Test with a sample referendum on testnet before mainnet usage

3. Document oracle endpoints and integration procedures for your implementation

## Security Notes

### Access Control

- **Contract Owner**: Only the deploying address can add/remove oracles
- **Oracle Authorization**: Only authorized oracles can verify voter eligibility
- **Voter Eligibility**: Only eligible, verified voters can cast votes
- **Double Voting Prevention**: Each voter can only vote once per referendum

### Best Practices

1. **Oracle Security**: Carefully vet oracle providers before authorization. Compromised oracles can manipulate voter eligibility.

2. **Referendum Parameters**: Set realistic start and end blocks to allow adequate participation time.

3. **Quorum Thresholds**: Choose thresholds that balance legitimacy with achievability. Very high thresholds may prevent valid referendums from passing.

4. **Execution Payloads**: Thoroughly test execution payloads before referendum creation. Payloads execute automatically upon approval.

5. **Block Height Planning**: Account for average block time (approximately 10 minutes on Stacks) when setting referendum timing.

6. **Oracle Redundancy**: Consider using multiple oracle sources and implementing oracle consensus mechanisms in production systems.

### Known Limitations

- Maximum 100 voters per batch verification transaction
- Execution payload size limited to 1024 bytes
- No built-in vote delegation mechanism
- Oracle trust model requires careful governance
- Referendum results are final and cannot be reversed once executed

### Audit Recommendations

Before production deployment:
- Conduct professional security audit of the contract
- Implement comprehensive test coverage
- Test oracle integration thoroughly
- Verify execution payload handling
- Review access control mechanisms
- Test edge cases (zero votes, tied votes, etc.)

## Contributing

Contributions are welcome! Please follow these guidelines:

1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass with `clarinet test`
5. Submit a pull request with detailed description

## License

This project is available for use under standard open source principles. Review the contract code and ensure it meets your requirements before deployment.

## Support

For issues, questions, or contributions:
- Open an issue on GitHub
- Review existing documentation
- Check Clarity language documentation at [clarity-lang.org](https://clarity-lang.org)

## Acknowledgments

Built on the Stacks blockchain using Clarity smart contracts. Special thanks to the Stacks and Clarity developer communities for tools and documentation.
