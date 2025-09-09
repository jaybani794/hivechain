# Hivechain: Smart Beekeeping DAO 🐝

A decentralized autonomous organization (DAO) for managing beekeeping cooperatives, tracking hive productivity, and facilitating collective decision-making in the apiculture industry.

## 🎯 Vision

Hivechain empowers beekeepers to form cooperatives, track hive performance, and make collective decisions about production, distribution, and sustainability practices. By leveraging blockchain technology, we create transparent and trustless systems for managing beekeeping operations.

## 🚀 Key Features

### Hive Management
- **Hive Registration**: Register individual hives with unique identifiers
- **Production Tracking**: Record honey production, quality metrics, and harvest data
- **Health Monitoring**: Track hive health status and inspection records
- **Ownership Transfer**: Secure transfer of hive ownership between beekeepers

### Cooperative Management
- **DAO Creation**: Form beekeeping cooperatives with customizable governance rules
- **Member Management**: Add/remove members, assign roles and responsibilities
- **Proposal System**: Create and vote on cooperative decisions
- **Treasury Management**: Manage collective funds and distribute profits

## 📋 Smart Contracts

### 1. Hive Registry (`hive-registry.clar`)
Manages individual hive data and operations:
- Hive registration and metadata
- Production logging and metrics
- Health status tracking
- Ownership transfers

### 2. Beekeeping Cooperative (`beekeeping-coop.clar`)
Handles DAO governance and cooperative management:
- Cooperative creation and configuration
- Member management and roles
- Proposal creation and voting
- Treasury and profit distribution

## 🛠 Technology Stack

- **Smart Contracts**: Clarity (Stacks blockchain)
- **Development**: Clarinet
- **Testing**: Vitest + TypeScript
- **Version Control**: Git

## 🏗 Project Structure

```
hivechain/
├── contracts/
│   ├── hive-registry.clar      # Hive management contract
│   └── beekeeping-coop.clar    # DAO governance contract
├── tests/
│   ├── hive-registry.test.ts   # Hive registry tests
│   └── beekeeping-coop.test.ts # Cooperative tests
├── settings/
│   ├── Devnet.toml            # Development network config
│   ├── Testnet.toml           # Test network config
│   └── Mainnet.toml           # Main network config
├── Clarinet.toml              # Project configuration
└── package.json               # Node.js dependencies
```

## 🚀 Getting Started

### Prerequisites
- [Clarinet](https://docs.hiro.so/clarinet) installed
- Node.js and npm
- Git

### Installation
```bash
git clone https://github.com/jaybani794/hivechain.git
cd hivechain
npm install
```

### Development
```bash
# Check contract syntax
clarinet check

# Run tests
npm test

# Deploy to devnet
clarinet deploy --network devnet
```

## 📖 Usage Examples

### Registering a Hive
```clarity
(contract-call? .hive-registry register-hive 
  "HIVE-001" 
  "Langstroth hive in north field"
  u50)  ;; initial bee population estimate
```

### Creating a Cooperative
```clarity
(contract-call? .beekeeping-coop create-cooperative
  "Sunny Valley Beekeepers"
  "Community-focused cooperative"
  u5)  ;; minimum members required
```

### Recording Production
```clarity
(contract-call? .hive-registry record-production
  "HIVE-001"
  u25  ;; kg of honey produced
  u95) ;; quality score (0-100)
```

## 🗳 Governance

Cooperatives use a democratic voting system where:
- Each member has voting rights
- Proposals require a minimum quorum
- Decisions are executed automatically when passed
- Treasury distributions are based on contribution metrics

## 🔒 Security Features

- **Access Control**: Function-level permissions and ownership verification
- **Input Validation**: Comprehensive parameter checking and error handling
- **State Management**: Consistent data integrity across operations
- **Audit Trail**: All actions are permanently recorded on-chain

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## 📄 License

This project is open source and available under the [MIT License](LICENSE).

## 🌟 Roadmap

- [x] Core hive registry functionality
- [x] Basic DAO governance system
- [ ] Integration with IoT sensors
- [ ] Mobile app for beekeepers
- [ ] Marketplace for honey trading
- [ ] Insurance and risk management features

---

**Built with 💚 for the beekeeping community**

*Hivechain - Where technology meets tradition in sustainable beekeeping.*
