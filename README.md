# 🏥 Health Micro-Insurance Pools

A decentralized peer-managed insurance system for local clinics and cooperatives built on Stacks blockchain.

## 🌟 Features

- 🏗️ **Create Insurance Pools**: Set up community-managed health insurance pools
- 👥 **Join Pools**: Become a member by paying premiums
- 💰 **Premium Payments**: Regular premium contributions to maintain membership
- 📋 **Submit Claims**: Request reimbursement for medical expenses
- 🗳️ **Peer Voting**: Community votes on claim approvals
- ⚡ **Automated Processing**: Claims processed based on community consensus

## 🚀 Getting Started

### Prerequisites

- Clarinet CLI installed
- Stacks wallet with STX tokens

### Installation

```bash
git clone <repository-url>
cd health-micro-insurance
clarinet console
```

## 📖 Usage

### Creating an Insurance Pool

```clarity
(contract-call? .health-micro-insurance create-pool "Local Clinic Pool" u1000000)
```

### Joining a Pool

```clarity
(contract-call? .health-micro-insurance join-pool u1)
```

### Paying Premiums

```clarity
(contract-call? .health-micro-insurance pay-premium u1)
```

### Submitting a Claim

```clarity
(contract-call? .health-micro-insurance submit-claim u1 u500000 "Emergency room visit")
```

### Voting on Claims

```clarity
(contract-call? .health-micro-insurance vote-on-claim u1 true)
```

### Processing Claims

```clarity
(contract-call? .health-micro-insurance process-claim u1)
```

## 🔍 Read-Only Functions

### Get Pool Information

```clarity
(contract-call? .health-micro-insurance get-pool u1)
```

### Get Member Information

```clarity
(contract-call? .health-micro-insurance get-member-info u1 'SP1234...)
```

### Get Claim Details

```clarity
(contract-call? .health-micro-insurance get-claim u1)
```

## 🏗️ Contract Structure

### Data Maps

- **pools**: Store pool information (name, admin, premium amount, funds)
- **pool-members**: Track member details and premium payments
- **claims**: Store claim information and voting results
- **claim-votes**: Record individual votes on claims

### Key Functions

1. **create-pool**: Initialize a new insurance pool
2. **join-pool**: Add new members to existing pools
3. **submit-claim**: Request reimbursement for medical expenses
4. **vote-on-claim**: Community voting on claim validity
5. **process-claim**: Execute approved claims and transfer funds

## 🔐 Security Features

- Member verification for all pool operations
- Sufficient funds validation before transfers
- Duplicate vote prevention
- Claim status tracking to prevent double processing
- Community consensus requirement for claim approval

## 💡 How It Works

1. **Pool Creation**: Community leaders create insurance pools with set premium amounts
2. **Member Onboarding**: Individuals join by paying initial premiums
3. **Premium Collection**: Regular premium payments maintain active membership
4. **Claim Submission**: Members submit medical expense claims with descriptions
5. **Community Voting**: Pool members vote on claim validity
6. **Claim Processing**: Approved claims trigger automatic fund transfers

## 🎯 Use Cases

- 🏥 Local clinic cooperatives
- 🌍 Rural community health insurance
- 👨‍⚕️ Healthcare worker mutual aid
- 🏘️ Neighborhood health support groups
- 🚑 Emergency medical expense pools

## 📊 Pool Management

Pool administrators can monitor:
- Total funds available
- Member count and activity
- Claim approval rates
- Premium collection status

## 🤝 Community Governance

- Peer-to-peer claim validation
- Democratic voting process
- Transparent fund management
- Community-driven decision making

## 🔮 Future Enhancements

- Multi-signature admin controls
- Tiered membership levels
- Automated premium reminders
- Integration with healthcare providers
- Mobile-friendly interfaces
```

**Git Commit Message:**
```
feat: implement health micro-insurance pools MVP with peer voting system
```

**GitHub Pull Request Title:**
```
🏥 Add Health Micro-Insurance Pools MVP - Peer-Managed Community Insurance
```

**GitHub Pull Request Description:**
```
## 🏥 Health Micro-Insurance Pools MVP

This PR introduces a decentralized health insurance system that enables local communities to create and manage their own insurance pools.

### ✨ What's Added

- **Pool Management**: Create and manage community insurance pools with customizable premiums
- **Membership System**: Join pools, pay premiums, and maintain active membership status
- **Claims Processing**: Submit medical expense claims with community peer review
- **Voting Mechanism**: Democratic voting system for claim approval/rejection
- **Fund Management**: Secure STX token handling with automated transfers
- **Read-Only Queries**: Comprehensive data access for pool and member information
