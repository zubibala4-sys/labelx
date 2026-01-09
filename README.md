A decentralized platform for crowdsourced training data labeling built on the Stacks blockchain using Clarity smart contracts.

## Overview

LabelX enables organizations and AI researchers to create microtasks for data labeling while providing workers with fair compensation for high-quality work. The platform uses consensus mechanisms to ensure accuracy and maintains reputation systems for both requesters and workers.

## Features

### For Requesters
- **Task Creation**: Create detailed labeling tasks with custom parameters
- **Budget Management**: Set rewards per task and total budget allocation
- **Quality Control**: Set accuracy requirements and difficulty levels
- **Automatic Consensus**: Built-in validation through multiple worker submissions
- **Flexible Categories**: Support for various data types and specializations

### For Workers
- **Profile System**: Build reputation and track performance metrics
- **Specialization**: Focus on specific data types or domains
- **Fair Rewards**: Transparent payment system with performance bonuses
- **Quality Tracking**: Maintain accuracy ratings and reputation scores
- **Flexible Participation**: Choose tasks based on skills and interests

### Platform Features
- **Consensus Mechanism**: Automatic validation when minimum submissions are reached
- **Escrow System**: Secure payment handling with automatic distribution
- **Reputation System**: Track performance for both requesters and workers
- **Anti-Fraud Protection**: Prevent duplicate submissions and gaming
- **Platform Statistics**: Comprehensive analytics and reporting

## Smart Contract Architecture

### Core Data Structures

#### Task Structure
```clarity
{
  requester: principal,
  title: (string-ascii 100),
  description: (string-ascii 500),
  reward-per-task: uint,
  total-budget: uint,
  max-submissions: uint,
  current-submissions: uint,
  consensus-threshold: uint,
  expiry-block: uint,
  status: uint,
  created-at: uint,
  category: (string-ascii 50),
  difficulty-level: uint, // 1-5 scale
  required-accuracy: uint, // percentage (0-100)
  data-hash: (string-ascii 64) // SHA256 hash of task data
}
```

#### Worker Profile
```clarity
{
  total-tasks-completed: uint,
  total-earnings: uint,
  accuracy-rating: uint, // 0-100
  reputation-score: uint, // 0-1000
  specialization: (string-ascii 50),
  joined-at: uint,
  is-verified: bool,
  total-submissions: uint,
  approved-submissions: uint
}
```

## Usage Guide

### Setting Up the Project

1. **Install Dependencies**
```bash
npm install
```

2. **Initialize Platform** (Contract Owner Only)
```clarity
(contract-call? .labelx-platform initialize-platform)
```

### For Workers

1. **Register as Worker**
```clarity
(contract-call? .labelx-platform register-worker "image-classification")
```

2. **Submit Work**
```clarity
(contract-call? .labelx-platform submit-work u1 "result-hash-here" u95)
```

3. **Claim Rewards**
```clarity
(contract-call? .labelx-platform claim-rewards u1)
```

### For Requesters

1. **Create Task**
```clarity
(contract-call? .labelx-platform create-task 
  "Image Classification Task"
  "Label images as cats or dogs"
  u1000000 ;; 1 STX reward per task
  u10      ;; Max 10 submissions
  u1000    ;; Expires in 1000 blocks
  "image-classification"
  u3       ;; Difficulty level 3
  u90      ;; 90% accuracy required
  "abc123...hash"
)
```

2. **Cancel Task** (if needed)
```clarity
(contract-call? .labelx-platform cancel-task u1)
```

## Key Functions

### Public Functions

- `initialize-platform()` - Initialize platform statistics (owner only)
- `create-task(...)` - Create a new labeling task
- `register-worker(specialization)` - Register as a worker
- `submit-work(task-id, result-hash, confidence-score)` - Submit work for a task
- `claim-rewards(task-id)` - Claim earned rewards
- `cancel-task(task-id)` - Cancel a task (requester only)
- `update-platform-fee(new-fee-rate)` - Update platform fee (owner only)

### Read-Only Functions

- `get-task(task-id)` - Get task details
- `get-submission(submission-id)` - Get submission details
- `get-worker-profile(worker)` - Get worker profile
- `get-requester-profile(requester)` - Get requester profile
- `get-task-assignment(task-id, worker)` - Get task assignment
- `get-task-consensus(task-id)` - Get consensus status
- `get-platform-stats(key)` - Get platform statistics
- `is-task-active(task-id)` - Check if task is active

## Task Lifecycle

1. **Creation**: Requester creates task with budget and parameters
2. **Open**: Workers can view and claim tasks
3. **In Progress**: Workers submit their results
4. **Consensus**: Platform evaluates submissions when threshold is met
5. **Completed**: Rewards are distributed to qualifying workers
6. **Closed**: Task is finalized and statistics updated

## Consensus Mechanism

The platform uses a simplified consensus mechanism where:
- Tasks require a minimum number of submissions (default: 3)
- When threshold is reached, consensus is automatically processed
- Rewards are distributed to workers who provided quality submissions
- The system tracks confidence scores and reviewer feedback

## Security Features

- **Access Control**: Role-based permissions for different functions
- **Input Validation**: Comprehensive parameter checking
- **Duplicate Prevention**: Workers cannot submit multiple times per task
- **Escrow Protection**: Funds are held securely until task completion
- **Time Limits**: Tasks have expiration blocks to prevent indefinite hanging

## Error Codes

- `u100` - Owner only operation
- `u101` - Resource not found
- `u102` - Unauthorized access
- `u103` - Invalid parameters
- `u104` - Insufficient funds
- `u105` - Task completed
- `u106` - Task expired
- `u107` - Already submitted
- `u108` - Invalid status
- `u109` - Consensus not reached

## Platform Economics

- **Platform Fee**: 0.5% (configurable by owner, max 10%)
- **Worker Rewards**: Based on task complexity and quality
- **Reputation System**: Influences future earnings potential
- **Bonus System**: Additional rewards for exceptional work

## Development

### Testing
```bash
npm test
```

### Contract Verification
```bash
clarinet check
```

### Local Development
```bash
clarinet console
```

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests for new functionality
5. Submit a pull request

## License

This project is licensed under the MIT License.

## Support

For questions, issues, or contributions, please visit our GitHub repository or contact the development team.

---

**Built with ❤️ on Stacks blockchain using Clarity smart contracts**