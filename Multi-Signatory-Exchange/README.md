# Multi-Party Digital Agreement Contract

## Overview

A comprehensive blockchain-based platform for creating, managing, and executing legally-binding digital agreements with multiple signatories. This smart contract provides automated escrow services, complete version control with audit trails, flexible participant management, and state-based workflow enforcement for secure business transactions.

## Features

- Multi-party agreement creation and management
- Cryptographic signature collection and verification
- Automated escrow and fund management
- Complete document version control and revision tracking
- Flexible participant permission system
- State-based workflow enforcement
- Platform fee management
- Comprehensive audit trails

## Contract Constants

### Configuration Limits
- **Maximum Signatories**: 10 participants per agreement
- **Minimum Agreement Duration**: 86,400 blocks
- **Maximum Platform Fee**: 1,000 basis points (10%)
- **Minimum Administrative Duration**: 3,600 blocks

### Agreement States
1. Draft
2. Negotiating
3. Awaiting Signatures
4. Partially Executed
5. Fully Executed
6. Fulfilled
7. Cancelled
8. Expired

## Core Functions

### Agreement Management

#### `initiate-agreement`
Creates a new multi-party agreement with complete validation.

**Parameters:**
- `title` (string-ascii 100): Agreement title
- `description` (string-ascii 500): Detailed description
- `participant-addresses` (list 10 principal): List of participant addresses
- `required-signature-count` (uint): Number of signatures needed
- `monetary-value` (uint): Total value in microSTX
- `duration-in-blocks` (uint): Agreement validity period
- `legal-terms` (string-ascii 1000): Legal terms and conditions

**Returns:** Agreement ID (uint)

**Validations:**
- Title must not be empty
- Description must be between 1-500 characters
- Must have at least 1 participant, maximum 10
- Required signatures must not exceed participant count
- Duration must meet minimum requirement
- Monetary value must be valid
- Terms must be between 1-1000 characters

#### `transition-state`
Updates the lifecycle state of an agreement.

**Parameters:**
- `agreement-id` (uint): Agreement identifier
- `new-state` (uint): New state value (1-8)

**Authorization:** Agreement creator only

#### `terminate-agreement`
Cancels an agreement before full execution.

**Parameters:**
- `agreement-id` (uint): Agreement identifier

**Authorization:** Agreement creator only

**Requirements:** Agreement must not be fully executed

### Document Revision System

#### `create-revision`
Creates a new version of the agreement document with change tracking.

**Parameters:**
- `agreement-id` (uint): Agreement identifier
- `updated-terms` (string-ascii 1000): New terms content
- `change-notes` (string-ascii 200): Description of changes

**Authorization:** Users with edit permissions

**Effects:**
- Creates new document revision
- Resets all participant signatures
- Updates agreement state to "negotiating"
- Increments version number

### Signature Collection

#### `add-signature`
Records a cryptographic signature from an authorized participant.

**Parameters:**
- `agreement-id` (uint): Agreement identifier
- `signature` (buff 64): 64-byte cryptographic signature

**Requirements:**
- Participant must not have already signed
- Agreement must not be expired
- Agreement must be awaiting signatures
- Signature must be exactly 64 bytes

**Effects:**
- Stores signature with timestamp
- Updates participant signing status
- Increments signature count
- Transitions to "fully executed" when threshold is met

### Escrow Management

#### `deposit-to-escrow`
Deposits funds into secure escrow for agreement execution.

**Parameters:**
- `agreement-id` (uint): Agreement identifier

**Requirements:**
- Caller must be registered participant
- Agreement must be fully executed
- Deposit amount must match agreement value

**Effects:**
- Transfers STX to contract
- Records escrow balance for depositor

#### `execute-agreement`
Completes agreement execution and distributes escrowed funds.

**Parameters:**
- `agreement-id` (uint): Agreement identifier

**Authorization:** Agreement creator only

**Requirements:**
- Agreement must be fully executed
- Agreement must not be expired

**Effects:**
- Deducts platform service fee
- Transfers net payment to originator
- Updates agreement state to "fulfilled"

### Read-Only Functions

#### `fetch-agreement`
Retrieves complete agreement metadata and status.

**Parameters:**
- `agreement-id` (uint): Agreement identifier

**Returns:** Agreement details or none

#### `fetch-legal-document`
Retrieves legal document content for an agreement.

**Parameters:**
- `agreement-id` (uint): Agreement identifier

**Returns:** Document details or none

#### `fetch-participant-info`
Retrieves participant metadata and signing status.

**Parameters:**
- `agreement-id` (uint): Agreement identifier
- `address` (principal): Participant address

**Returns:** Participant information or none

#### `fetch-signature`
Retrieves stored cryptographic signature for a participant.

**Parameters:**
- `agreement-id` (uint): Agreement identifier
- `address` (principal): Participant address

**Returns:** Signature details or none

#### `fetch-revision`
Retrieves specific document revision from version history.

**Parameters:**
- `agreement-id` (uint): Agreement identifier
- `version` (uint): Version number

**Returns:** Revision details or none

#### `fetch-escrow-balance`
Retrieves escrow balance for a specific depositor.

**Parameters:**
- `agreement-id` (uint): Agreement identifier
- `address` (principal): Depositor address

**Returns:** Balance amount or none

#### `fetch-usage-metric`
Retrieves platform usage statistic by metric name.

**Parameters:**
- `metric` (string-ascii 30): Metric identifier

**Returns:** Metric value or none

#### `get-total-agreements`
Returns total count of agreements created on the platform.

**Returns:** Total agreement count (uint)

#### `is-executable`
Determines if an agreement meets all criteria for execution.

**Parameters:**
- `agreement-id` (uint): Agreement identifier

**Returns:** Boolean indicating executability

### Administrative Functions

#### `set-platform-fee`
Updates platform service fee percentage.

**Parameters:**
- `new-fee-basis-points` (uint): New fee in basis points (max 1000)

**Authorization:** Contract administrator only

#### `set-minimum-duration`
Updates minimum agreement duration requirement.

**Parameters:**
- `new-minimum` (uint): New minimum duration in blocks

**Authorization:** Contract administrator only

**Requirements:** Must be at least 3,600 blocks

#### `withdraw-fees`
Withdraws accumulated platform service fees.

**Parameters:**
- `amount` (uint): Amount to withdraw in microSTX

**Authorization:** Contract administrator only

#### `force-cancel`
Emergency termination override function.

**Parameters:**
- `agreement-id` (uint): Agreement identifier

**Authorization:** Contract administrator only

## Error Codes

### Authorization Errors (100-199)
- **100**: Owner-only operation
- **101**: Agreement not found
- **102**: Unauthorized access
- **103**: Invalid state
- **104**: Already signed
- **105**: Invalid amount
- **106**: Agreement expired
- **107**: Insufficient balance
- **108**: Invalid participant
- **109**: Agreement finalized
- **110**: Invalid revision

### Validation Errors (400-599)
- **400**: Invalid title
- **401**: Invalid participants count
- **402**: Too many participants
- **403**: Invalid required signatures
- **404**: Signatures exceed participants
- **405**: Duration too short
- **500**: Fee too high
- **501**: Duration too short for admin
- **502**: Invalid description
- **503**: Invalid terms
- **504**: Invalid signature format
- **505**: Invalid change description

## Usage Examples

### Creating an Agreement

```clarity
(contract-call? .multi-party-agreement initiate-agreement
  "Partnership Agreement"
  "Strategic partnership between parties for project development"
  (list 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM 
        'ST2CY5V39NHDPWSXMW9QDT3HC3GD6Q6XX4CFRK9AG)
  u2
  u1000000
  u100000
  "Terms and conditions of the partnership agreement..."
)
```

### Adding a Signature

```clarity
(contract-call? .multi-party-agreement add-signature
  u1
  0x1234567890abcdef...  ;; 64-byte signature
)
```

### Executing an Agreement

```clarity
(contract-call? .multi-party-agreement execute-agreement u1)
```

## Security Considerations

- All monetary transactions are validated for overflow protection
- Cryptographic signatures are verified for correct format
- State transitions enforce business logic constraints
- Authorization checks prevent unauthorized access
- Escrow funds are held in contract until execution
- Platform fees are calculated using basis points to prevent rounding errors

## Platform Metrics

The contract tracks the following metrics:
- Total agreements created
- Total signatures collected
- Escrow deposits made
- Completed agreements