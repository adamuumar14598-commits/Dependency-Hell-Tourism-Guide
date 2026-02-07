# Dependency Hell Tourism Guide

An interactive blockchain-based system for exploring and analyzing the complex dependency trees in modern software projects. This smart contract platform provides tools to measure transitive dependency depths and simulate the cascading effects of dependency failures.

## Overview

The Dependency Hell Tourism Guide is a Clarity smart contract project designed to help developers understand and navigate the intricate web of package dependencies. Built on the Stacks blockchain, this system offers two core functionalities:

1. **Transitive Dependency Depth Calculator**: Analyzes and tracks how many layers deep dependencies go before encountering outdated or deprecated packages
2. **Leftpad Incident Simulator**: Demonstrates the fragility of dependency chains by simulating removal scenarios and their cascading impacts

## Features

### Transitive Dependency Depth Calculator
- Registers and tracks packages with their metadata (name, version, update timestamp)
- Calculates dependency chain depths
- Identifies outdated packages (not updated in over 2 years)
- Records deprecation status and README warnings
- Maps complete dependency trees
- Provides depth analysis for any package in the registry

### Leftpad Incident Simulator
- Simulates package removal events
- Tracks affected downstream dependencies
- Records incident history and impact metrics
- Monitors package health and criticality scores
- Analyzes cascade failure patterns
- Provides emergency restoration capabilities

## Architecture

The system consists of two independent smart contracts:

- `transitive-dependency-depth-calculator.clar`: Handles package registration, dependency mapping, and depth calculations
- `leftpad-incident-simulator.clar`: Manages removal simulations, impact tracking, and incident analysis

Both contracts use Clarity's native data structures and avoid cross-contract calls for maximum efficiency and security.

## Smart Contract Details

### Data Types

**Package Structure:**
- Package ID (uint)
- Name (string-ascii 100)
- Version (string-ascii 20)
- Last update block height
- Deprecation status
- Owner address

**Dependency Relationships:**
- Parent package → Child package mappings
- Depth calculations
- Transitive dependency chains

**Incident Records:**
- Removed package details
- Impact radius (number of affected packages)
- Timestamp and simulator address
- Recovery status

### Key Functions

#### Calculator Contract
- `register-package`: Add new packages to the registry
- `add-dependency`: Link packages in dependency relationships
- `calculate-depth`: Compute transitive dependency depth
- `check-outdated-status`: Identify packages not updated recently
- `get-package-info`: Retrieve complete package metadata

#### Simulator Contract
- `register-package-for-simulation`: Add packages to simulation environment
- `simulate-removal`: Execute package removal scenario
- `record-incident`: Log removal events and impacts
- `calculate-impact`: Determine cascade failure radius
- `restore-package`: Undo simulation effects
- `get-incident-history`: View all recorded incidents

## Usage

### Registering a Package
```clarity
(contract-call? .transitive-dependency-depth-calculator register-package 
    "express" 
    "4.18.2"
    true)
```

### Adding Dependencies
```clarity
(contract-call? .transitive-dependency-depth-calculator add-dependency 
    u1  ;; parent package ID
    u2) ;; child package ID
```

### Calculating Depth
```clarity
(contract-call? .transitive-dependency-depth-calculator calculate-depth u1)
```

### Simulating Package Removal
```clarity
(contract-call? .leftpad-incident-simulator simulate-removal 
    u1      ;; package ID
    u150)   ;; estimated impact count
```

## Testing

Run the test suite using:
```bash
clarinet test
```

Verify contract syntax:
```bash
clarinet check
```

## Development Setup

### Prerequisites
- Clarinet installed ([installation guide](https://docs.hiro.so/clarinet))
- Stacks wallet for deployment
- Node.js for running tests

### Local Development
1. Clone this repository
2. Navigate to the project directory
3. Run `clarinet console` to interact with contracts
4. Use `clarinet check` to validate syntax

## Security Considerations

- All package operations require authorization from the contract owner
- Read-only functions prevent unauthorized state modifications
- Input validation prevents malformed data entry
- No cross-contract dependencies reduce attack surface
- Block height tracking provides temporal accuracy

## Use Cases

1. **Dependency Auditing**: Organizations can map their entire dependency tree and identify risks
2. **Educational Tool**: Helps developers understand the fragility of modern package ecosystems
3. **Research Platform**: Provides data for analyzing dependency management patterns
4. **Risk Assessment**: Calculates potential impact of package maintainer actions

## Limitations

- Simulations do not affect actual package registries
- Depth calculations are bounded to prevent excessive computation
- Package metadata must be manually registered
- No automated npm/yarn registry integration

## Future Enhancements

- Automated package registry integration
- Real-time dependency monitoring
- Community-driven deprecation flagging
- Advanced impact visualization
- Multi-chain package tracking

## Contributing

Contributions are welcome! Please ensure:
- Code passes `clarinet check`
- Tests are included for new features
- Documentation is updated accordingly
- Commit messages follow conventional format

## License

MIT License - See LICENSE file for details

## Support

For issues, questions, or contributions:
- Open an issue on GitHub
- Submit pull requests with detailed descriptions
- Join our community discussions

---

**Co-Authored-By: Warp <agent@warp.dev>**
