# Affordable Housing Lottery System

## Overview

The Affordable Housing Lottery System is a blockchain-based solution designed to ensure transparent and fair allocation of subsidized housing units using provably fair randomness. This decentralized platform eliminates bias, prevents manipulation, and provides verifiable outcomes for all stakeholders.

## Core Purpose

This system addresses critical challenges in affordable housing allocation by:
- Implementing transparent applicant verification with income and family size documentation
- Utilizing Verifiable Random Functions (VRF) for provably fair lottery selections
- Creating immutable records of all lottery activities and outcomes
- Providing fallback queues and appeal mechanisms for rejected applicants
- Ensuring equitable access to subsidized housing opportunities

## System Architecture

### Smart Contracts

#### 1. Applicant Registry Contract
Manages whitelist-verified applicants with comprehensive eligibility documentation.

**Key Features:**
- Applicant registration with KYC verification
- Income proof validation and storage
- Family size and composition tracking
- Priority tier assignments (emergency, high, medium, low)
- Document hash storage for proof verification
- Eligibility status management

**Core Functions:**
- Register new applicants with complete documentation
- Update applicant information and status
- Verify income requirements
- Assign and modify priority tiers
- Track application history
- Query applicant eligibility

#### 2. Lottery Allocator Contract
Implements VRF-based random selection with transparent allocation mechanisms.

**Key Features:**
- VRF-powered random selection for fairness
- Multiple lottery rounds support
- Fallback queue management for unselected applicants
- Appeal mechanism for rejected applications
- Unit allocation tracking
- Winner verification and confirmation

**Core Functions:**
- Initiate lottery rounds with unit specifications
- Execute VRF-based random selection
- Allocate housing units to winners
- Manage waiting lists and fallback queues
- Process appeals and re-evaluations
- Generate verifiable lottery results

## Technical Specifications

### Data Types
- **Applicant Records**: Identity hashes, income levels, family size, priority tiers, timestamps
- **Lottery Records**: Round IDs, participant lists, VRF seeds, winner selections, unit allocations
- **Appeal Records**: Applicant references, appeal reasons, review status, outcomes

### Priority Tiers
1. **Emergency Priority**: Homeless, domestic violence survivors, displacement victims
2. **High Priority**: Extremely low income (< 30% AMI), large families, seniors, disabled
3. **Medium Priority**: Low income (30-50% AMI), veterans, essential workers
4. **Low Priority**: Moderate income (50-80% AMI), general applicants

### Eligibility Criteria
- Income verification against Area Median Income (AMI) thresholds
- Family size documentation
- Residency requirements
- Credit and background checks (off-chain verification)
- Previous housing assistance history

## Use Cases

1. **Applicant Registration**: Prospective tenants submit applications with income and family documentation
2. **Eligibility Verification**: Housing authorities review and approve qualified applicants
3. **Lottery Execution**: System randomly selects winners using VRF for available units
4. **Unit Allocation**: Winners receive housing unit assignments with lease terms
5. **Waiting List Management**: Unselected applicants join priority-based queues
6. **Appeal Processing**: Rejected applicants can appeal decisions with supporting evidence
7. **Outcome Verification**: All stakeholders can verify lottery fairness and results

## Benefits

### For Applicants
- Transparent selection process
- Fair and unbiased allocation
- Clear priority tier understanding
- Appeal rights and mechanisms
- Verifiable lottery outcomes

### For Housing Authorities
- Reduced administrative burden
- Elimination of favoritism and corruption
- Automated record-keeping
- Compliance with fair housing regulations
- Auditable allocation history

### For Public Oversight
- Complete transparency of selection process
- Verifiable randomness in lottery execution
- Immutable audit trails
- Data-driven policy improvements
- Public trust in allocation fairness

## Development

This project is built using Clarinet and Clarity smart contract language for the Stacks blockchain.

### Prerequisites
- Clarinet CLI
- Node.js and npm
- Git

### Project Structure
```
contracts/
  ├── applicant-registry.clar
  └── lottery-allocator.clar
tests/
  ├── applicant-registry.test.ts
  └── lottery-allocator.test.ts
settings/
  ├── Devnet.toml
  ├── Testnet.toml
  └── Mainnet.toml
```

### Testing
```bash
clarinet check
clarinet test
```

## Privacy and Security

- Personal identifiable information stored as hashes
- Income verification through secure document hashes
- Role-based access control for housing authorities
- Immutable lottery results prevent tampering
- VRF ensures unpredictable and verifiable randomness
- Compliance with fair housing laws and regulations

## Fairness Guarantees

### VRF-Based Selection
- Cryptographically secure random number generation
- Publicly verifiable randomness source
- No possibility of pre-determination or manipulation
- Transparent seed values and selection algorithms

### Priority System
- Clear tier definitions and criteria
- Consistent application of priority rules
- Documented tier assignment reasoning
- Regular review and updates of priority categories

## Deployment Workflow

1. Deploy applicant registry contract
2. Configure priority tier definitions and income thresholds
3. Deploy lottery allocator contract
4. Register housing authority administrators
5. Open application period for eligible applicants
6. Verify and approve qualified applicants
7. Execute lottery round for available units
8. Allocate units to winners
9. Maintain waiting lists and process appeals

## Compliance

- Fair Housing Act compliance
- Equal opportunity housing requirements
- HUD regulations adherence
- Local housing authority guidelines
- Data protection and privacy standards

## Roadmap

- [x] Core contract development
- [ ] Integration with housing authority systems
- [ ] Mobile application for applicants
- [ ] Dashboard for housing administrators
- [ ] Real-time lottery broadcasting
- [ ] Multi-jurisdiction support
- [ ] Advanced analytics and reporting

## License

This project is open source and available for public housing innovation.

## Contact

For questions, implementation inquiries, or collaboration opportunities, please reach out through the project repository.
