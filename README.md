# ⏰ Time-Locked Inheritance Vaults

A Clarity smart contract for Stacks blockchain that enables secure inheritance management through time-locked vaults and oracle-verified events.

## 🎯 Overview

Time-Locked Inheritance Vaults allows users to:
- 🔐 Create inheritance vaults with STX funds
- ⏳ Set time-based unlock conditions  
- 👥 Designate heirs for fund distribution
- 🔮 Enable oracle-verified death proof for early release
- 🚨 Emergency withdrawal before unlock time

## 📋 Features

### Core Functionality
- **Vault Creation**: Lock STX with time-based release conditions
- **Heir Management**: Designate and update beneficiaries
- **Time-Lock**: Funds release after specified block height
- **Oracle Integration**: Death verification for early release
- **Emergency Controls**: Owner withdrawal before time-lock expiry

### Security Features
- ✅ Owner-only vault management
- ✅ Heir-only inheritance claiming
- ✅ Oracle-verified death proof
- ✅ Prevents self-inheritance
- ✅ Single-use vault releases

## 🚀 Usage

### Creating a Vault
```clarity
(contract-call? .time-locked-inheritance-vaults create-vault 'SP2HEIR123... u1000000)
```

### Oracle Death Verification
```clarity
(contract-call? .time-locked-inheritance-vaults oracle-verify-death u0)
```

### Releasing Inheritance
```clarity
(contract-call? .time-locked-inheritance-vaults release-inheritance u0)
```

### Emergency Withdrawal
```clarity
(contract-call? .time-locked-inheritance-vaults emergency-withdraw u0)
```

### Updating Heir
```clarity
(contract-call? .time-locked-inheritance-vaults update-heir u0 'SP2NEWHEIR123...)
```

### Extending Lock Time
```clarity
(contract-call? .time-locked-inheritance-vaults extend-lock-time u0 u2000000)
```

## 📖 Read-Only Functions

### Get Vault Details
```clarity
(contract-call? .time-locked-inheritance-vaults get-vault u0)
```

### Get Owner's Vaults
```clarity
(contract-call? .time-locked-inheritance-vaults get-owner-vaults 'SP2OWNER123...)
```

### Check Unlock Status
```clarity
(contract-call? .time-locked-inheritance-vaults is-vault-unlocked u0)
```

### Get Current Block Height
```clarity
(contract-call? .time-locked-inheritance-vaults get-current-height)
```

## 🔧 Development

### Prerequisites
- [Clarinet](https://docs.hiro.so/clarinet/getting-started) installed
- Node.js for testing

### Setup
```bash
# Clone the repository
git clone <repository-url>

# Navigate to project
cd time-locked-inheritance-vaults

# Install dependencies
npm install

# Run tests
clarinet test
```

### Testing
```bash
# Run all tests
npm test

# Run specific test
clarinet test tests/vault-creation-test.ts
```

## 📊 Contract Structure

### Data Variables
- `next-vault-id`: Auto-incrementing vault identifier
- `oracle-principal`: Authorized death verification oracle

### Maps
- `vaults`: Core vault data storage
- `vault-owners`: Owner → vault ID mappings

### Error Codes
- `u1`: Unauthorized access
- `u2`: Vault not found  
- `u3`: Already released
- `u4`: Time-locked
- `u5`: Insufficient balance
- `u6`: Invalid heir
- `u7`: Oracle not verified

## 🔐 Security Considerations

- ⚠️ **Oracle Trust**: Oracle has authority to verify death proofs
- ⚠️ **Time Accuracy**: Block height determines unlock timing
- ⚠️ **Emergency Access**: Owners can withdraw before time-lock expires
- ⚠️ **Single Release**: Each vault can only be released once

## 💡 Use Cases

- 👨‍👩‍👧‍👦 **Family Inheritance**: Secure wealth transfer to family members
- 🏢 **Business Succession**: Automated business asset distribution  
- 💰 **Trust Funds**: Time-based fund releases for beneficiaries
- 📄 **Wills Integration**: Blockchain-based will execution

## 🤝 Contributing

1. Fork the repository
2. Create your feature branch (`git checkout -b feature/AmazingFeature`)
3. Commit your changes (`git commit -m 'Add some AmazingFeature'`)
4. Push to the branch (`git push origin feature/AmazingFeature`)
5. Open a Pull Request

## 📄 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

---

**⚡ Built with Clarity on Stacks blockchain**
