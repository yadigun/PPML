# Privacy-Preserving Machine Learning (PPML) Contract

A Clarity smart contract enabling federated learning with encrypted model updates on the Stacks blockchain. This contract facilitates collaborative machine learning while preserving data privacy through encrypted gradient sharing.

## Overview

The PPML contract implements a decentralized federated learning system where:
- Model creators can launch training initiatives
- Participants contribute encrypted model updates without revealing raw data
- Aggregated models are computed from encrypted gradients
- Reputation systems incentivize quality contributions
- Stake-based participation ensures commitment

## Key Features

### Privacy Preservation
- **Encrypted Gradients**: All model updates are submitted as encrypted data (up to 1024 bytes)
- **Commitment Hashes**: Cryptographic commitments ensure update integrity
- **No Raw Data Exposure**: Participants never reveal their private training data
- **On-Chain Verification**: Updates are verifiable without decryption

### Federated Learning
- **Multi-Round Training**: Support for iterative model improvement
- **Aggregated Models**: Creator combines participant updates per round
- **Minimum Participant Threshold**: Ensures sufficient data diversity
- **Round-Based Coordination**: Synchronized training cycles

### Economic Incentives
- **Stake Requirements**: Participants must stake STX to join models
- **Reward Pools**: Contributors earn from model reward pools
- **Reputation System**: Track record of successful contributions
- **Platform Fees**: Sustainable ecosystem maintenance

### Model Ownership
- **NFT-Based Ownership**: Each model is represented as an NFT
- **Transferable Rights**: Model creators can transfer ownership
- **Creator Controls**: Start/stop training, aggregate results, manage lifecycle

## Architecture

### Core Components

#### Models
Each model tracks:
- Creator and ownership (via NFT)
- Model hash (current state identifier)
- Training status (active/training/completed/paused)
- Current training round
- Participant count and requirements
- Reward pool balance

#### Participants
Participant records include:
- Stake amount
- Contribution count
- Total rewards earned
- Active status
- Join timestamp

#### Model Updates
Encrypted submissions contain:
- Encrypted gradient data (1024-byte buffer)
- Commitment hash (32-byte)
- Verification status
- Submission timestamp

#### Reputation System
Tracks per participant:
- Total contributions
- Successful rounds
- Overall reputation score (0-100)

## Error Codes

```clarity
u100: Owner-only operation
u101: Not authorized
u102: Model not found
u103: Invalid data
u104: Already exists
u105: Not a participant
u106: Model locked
u107: Insufficient stake
u108: Training closed
u109: Invalid round
u110: Already submitted
```

## Status Constants

```clarity
status-active (u1):    Model accepting participants
status-training (u2):  Training round in progress
status-completed (u3): Model training finished
status-paused (u4):    Temporarily suspended
```

## Functions Reference

### Model Management

#### `create-model`
Create a new federated learning model.
```clarity
(create-model 
  (model-hash (buff 32))
  (description (string-utf8 256))
  (min-participants uint)
  (initial-reward-pool uint)
)
```
**Returns**: Model ID
**Requirements**: None

#### `start-training-round`
Begin a new training round.
```clarity
(start-training-round (model-id uint))
```
**Requirements**: 
- Must be model creator
- Minimum participants joined
- Model status is active

#### `complete-model`
Mark model training as complete.
```clarity
(complete-model (model-id uint))
```
**Requirements**: Must be model creator

### Participant Actions

#### `join-model`
Join a model as a participant with stake.
```clarity
(join-model (model-id uint) (stake-amount uint))
```
**Requirements**:
- Stake >= minimum stake amount
- Model is active
- Not already a participant

#### `submit-encrypted-update`
Submit encrypted gradient for current round.
```clarity
(submit-encrypted-update
  (model-id uint)
  (round uint)
  (encrypted-gradient (buff 1024))
  (commitment-hash (buff 32))
)
```
**Requirements**:
- Must be active participant
- Round matches current round
- Model is in training status
- Haven't already submitted this round

#### `withdraw-stake`
Withdraw stake after model completion.
```clarity
(withdraw-stake (model-id uint))
```
**Requirements**:
- Model is completed or paused
- Must be active participant

### Aggregation

#### `aggregate-round`
Aggregate participant updates and advance round.
```clarity
(aggregate-round
  (model-id uint)
  (round uint)
  (aggregated-hash (buff 32))
  (participant-list (list 100 principal))
)
```
**Requirements**:
- Must be model creator
- Round matches current round
- Model is in training status

**Process**:
1. Stores aggregated model hash
2. Distributes rewards to participants
3. Advances to next round

### Economic Functions

#### `add-reward-pool`
Add funds to model reward pool.
```clarity
(add-reward-pool (model-id uint) (amount uint))
```
**Requirements**: Amount > 0

### Query Functions

#### `get-model`
Retrieve model details.
```clarity
(get-model (model-id uint))
```

#### `get-model-participant`
Get participant information for a model.
```clarity
(get-model-participant (model-id uint) (participant principal))
```

#### `get-model-update`
Retrieve specific round update.
```clarity
(get-model-update (model-id uint) (round uint) (participant principal))
```

#### `get-aggregated-model`
Get aggregated model for a round.
```clarity
(get-aggregated-model (model-id uint) (round uint))
```

#### `get-participant-reputation`
Check participant's reputation.
```clarity
(get-participant-reputation (participant principal))
```

### Administrative

#### `update-min-stake`
Update minimum stake requirement (owner only).
```clarity
(update-min-stake (new-amount uint))
```

#### `update-platform-fee`
Update platform fee percentage (owner only).
```clarity
(update-platform-fee (new-fee uint))
```
**Range**: 0-100 (percentage)

#### `transfer-model-ownership`
Transfer model NFT to new owner.
```clarity
(transfer-model-ownership (model-id uint) (new-owner principal))
```

## Usage Examples

### Creating a Model

```clarity
;; Create a federated learning model for image classification
(contract-call? .privacy-ml create-model
  0x1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef  ;; initial model hash
  u"Image Classification Model v1"
  u3      ;; minimum 3 participants
  u5000000 ;; 5 STX reward pool
)
;; Returns: (ok u1) - model ID
```

### Joining as Participant

```clarity
;; Stake 1 STX to join model
(contract-call? .privacy-ml join-model
  u1           ;; model-id
  u1000000     ;; 1 STX in micro-STX
)
```

### Submitting Encrypted Update

```clarity
;; Submit encrypted gradient for round 0
(contract-call? .privacy-ml submit-encrypted-update
  u1    ;; model-id
  u0    ;; round
  0x...encrypted-gradient-data...  ;; 1024 bytes
  0x...commitment-hash...          ;; 32 bytes
)
```

### Starting Training

```clarity
;; Model creator starts training round
(contract-call? .privacy-ml start-training-round u1)
```

### Aggregating Updates

```clarity
;; Creator aggregates round 0 updates
(contract-call? .privacy-ml aggregate-round
  u1    ;; model-id
  u0    ;; round
  0x...aggregated-model-hash...  ;; 32 bytes
  (list 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM 
        'ST2CY5V39NHDPWSXMW9QDT3HC3GD6Q6XX4CFRK9AG)
)
```

### Withdrawing Stake

```clarity
;; After model completion, withdraw stake
(contract-call? .privacy-ml withdraw-stake u1)
```

## Use Cases

### 1. Healthcare Data Collaboration
- Hospitals train on patient data without sharing records
- Encrypted model updates preserve HIPAA compliance
- Aggregated model benefits all participants
- Reputation system ensures quality contributions

### 2. Financial Fraud Detection
- Banks collaborate on fraud detection models
- No customer data leaves institutional boundaries
- Collective intelligence improves detection rates
- Stake requirements ensure serious participation

### 3. IoT Device Learning
- Smart devices contribute sensor data insights
- Edge computing with privacy guarantees
- Reward incentivizes device participation
- On-chain verification prevents manipulation

### 4. Decentralized AI Research
- Academic institutions collaborate transparently
- Model evolution tracked on blockchain
- Fair attribution through reputation scores
- Open science with privacy preservation

### 5. Privacy-Preserving Recommendation Systems
- Users contribute preference signals without revealing identities
- Cross-platform learning without data silos
- Token rewards for quality contributions
- Verifiable model improvements

## Security Considerations

### Cryptographic Requirements
- **Strong Encryption**: Use established encryption schemes (e.g., AES-256, homomorphic encryption)
- **Commitment Schemes**: Implement secure hash-based commitments
- **Key Management**: Off-chain key distribution required
- **Gradient Clipping**: Prevent gradient-based privacy attacks

### Economic Security
- **Stake Slashing**: Consider implementing penalties for malicious behavior
- **Sybil Resistance**: Minimum stake prevents cheap identity creation
- **Reward Calculation**: Verify fair distribution in aggregation
- **Front-Running**: Consider commit-reveal patterns for sensitive operations

### Privacy Guarantees
- **Differential Privacy**: Apply noise addition off-chain before encryption
- **Secure Aggregation**: Use multi-party computation protocols
- **Model Inversion**: Implement gradient perturbation techniques
- **Inference Attacks**: Limit information leakage through updates

### Smart Contract Security
- **Reentrancy**: All STX transfers use proper patterns
- **Access Control**: Creator and participant permissions enforced
- **Integer Overflow**: Clarity prevents overflow by design
- **State Consistency**: Round-based coordination prevents race conditions

## Off-Chain Components

This contract requires off-chain infrastructure:

### Encryption Layer
- Client-side encryption libraries
- Key exchange protocols
- Homomorphic encryption for aggregation
- Secure enclaves for computation

### Aggregation Service
- Secure multi-party computation
- Gradient aggregation algorithms
- Model combination logic
- Result verification

### Coordination Layer
- Round synchronization
- Participant communication
- Update collection
- Result broadcasting

## Testing

### Unit Tests
```bash
clarinet test tests/ppml_test.ts
```

### Test Scenarios
1. Model lifecycle (create → train → complete)
2. Participant join/leave flows
3. Multi-round training cycles
4. Reward distribution
5. Reputation updates
6. Stake withdrawal
7. Ownership transfer
8. Error conditions

### Integration Testing
- Mock encrypted updates
- Simulate multiple participants
- Test aggregation logic
- Verify economic flows

## Deployment

### Prerequisites
- Clarinet v1.0.0+
- Stacks wallet with sufficient STX
- Off-chain encryption infrastructure

### Testnet Deployment
```bash
# Check contract
clarinet check

# Run tests
clarinet test

# Deploy to testnet
clarinet deploy --testnet
```

### Mainnet Deployment
```bash
# Final verification
clarinet check
clarinet test

# Deploy to mainnet
clarinet deploy --mainnet
```

### Post-Deployment
1. Set appropriate minimum stake
2. Configure platform fees
3. Deploy off-chain services
4. Document encryption standards
5. Publish integration guides

## Integration Guide

### Client SDK Structure
```typescript
interface PPMLClient {
  createModel(params: ModelParams): Promise<number>;
  joinModel(modelId: number, stake: number): Promise<boolean>;
  encryptAndSubmit(modelId: number, round: number, gradient: number[]): Promise<boolean>;
  downloadAggregatedModel(modelId: number, round: number): Promise<ModelWeights>;
}
```

### Encryption Format
```
Encrypted Update Structure:
- Algorithm: AES-256-GCM or Paillier Homomorphic
- IV/Nonce: 16 bytes
- Encrypted Data: Variable (up to 1008 bytes)
- Auth Tag: 16 bytes (if using GCM)
```

### Commitment Scheme
```
Commitment Hash = SHA256(encrypted_gradient || participant_address || salt)
```
