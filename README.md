# Medical Records Vault

A secure healthcare platform that gives patients full control over their medical records while enabling seamless, privacy-preserving sharing with healthcare providers. Patients own their encrypted health data and can grant granular access permissions to doctors, specialists, pharmacies, and insurance companies. The platform includes automated emergency access protocols and audit trails for all data interactions.

## 🏗️ Architecture Overview

```mermaid
graph TB
    Patient[Patient] --> PatientVault[Patient Vault Contract]
    Provider[Healthcare Provider] --> ProviderGateway[Provider Gateway Contract]
    PatientVault --> Blockchain[(Stacks Blockchain)]
    ProviderGateway --> Blockchain
    PatientVault --> |Encrypted Records| IPFS[(IPFS Storage)]
    PatientVault --> |Access Logs| AuditTrail[Immutable Audit Trail]
    ProviderGateway --> |Emergency Access| EmergencyProtocol[Emergency Override]
    EmergencyProtocol --> PatientVault
```

## ✨ Key Features

### 🔐 Patient Data Sovereignty
- **Full Ownership**: Patients maintain complete control over their medical records
- **Granular Permissions**: Fine-grained access control for different types of medical data
- **Encryption by Default**: All medical records are encrypted using patient-controlled keys
- **Revocable Access**: Patients can revoke access permissions at any time

### 🏥 Provider Integration
- **Seamless Access Requests**: Healthcare providers can request access to specific medical data
- **Professional Verification**: Provider credentials are verified on-chain
- **Secure Data Sharing**: Encrypted data sharing between authorized medical professionals
- **Compliance Tracking**: Automatic compliance monitoring for healthcare regulations

### 🚨 Emergency Protocols  
- **Emergency Override**: Automated protocols for emergency medical situations
- **Life-Critical Access**: Immediate access to critical medical information when needed
- **Audit Trail Preservation**: All emergency accesses are logged and auditable
- **Recovery Mechanisms**: Secure recovery options for patients and authorized representatives

### 📊 Audit & Compliance
- **Immutable Logs**: All data access attempts and approvals are permanently recorded
- **Regulatory Compliance**: Built-in support for HIPAA, GDPR, and other healthcare regulations  
- **Transparent History**: Complete audit trail of all medical data interactions
- **Privacy Analytics**: Analytics on data sharing patterns without compromising privacy

## 📁 Smart Contracts

### Patient Vault Contract (`patient-vault.clar`)
Manages encrypted patient medical records, handles access permissions and consent management, and maintains immutable audit logs of all data access requests and approvals.

**Key Functions:**
- `store-medical-record`: Securely store encrypted medical records
- `grant-access`: Grant access permissions to healthcare providers
- `revoke-access`: Revoke previously granted access permissions
- `update-consent`: Update consent preferences and access rules
- `get-access-history`: Retrieve complete audit trail of data access

### Provider Gateway Contract (`provider-gateway.clar`) 
Enables healthcare providers to request patient data access, processes emergency override protocols, and facilitates secure data sharing between authorized medical professionals.

**Key Functions:**
- `request-access`: Request access to specific patient medical data
- `emergency-override`: Execute emergency access protocols
- `share-with-provider`: Securely share data with other authorized providers
- `verify-credentials`: Verify healthcare provider credentials
- `update-provider-status`: Update provider verification and status

## 🚀 Getting Started

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v2.0+
- [Node.js](https://nodejs.org/) v18+ 
- [Git](https://git-scm.com/)

### Installation

1. **Clone the repository**
   ```bash
   git clone https://github.com/davejohn1/medical-records-vault.git
   cd medical-records-vault
   ```

2. **Install dependencies**
   ```bash
   npm install
   ```

3. **Initialize Clarinet development environment**
   ```bash
   clarinet check
   ```

4. **Run tests**
   ```bash
   npm test
   ```

### Development Workflow

1. **Start local development blockchain**
   ```bash
   clarinet console
   ```

2. **Deploy contracts to devnet**
   ```bash
   clarinet deployments apply -e devnet
   ```

3. **Run contract interactions**
   ```bash
   clarinet run scripts/interact.ts
   ```

## 🧪 Testing

The project includes comprehensive tests for all smart contract functionality:

- **Unit Tests**: Individual function testing for each contract
- **Integration Tests**: Cross-contract interaction testing  
- **Security Tests**: Access control and permission validation
- **Emergency Protocol Tests**: Emergency override functionality testing

```bash
# Run all tests
npm test

# Run specific test suite
npm test patient-vault
npm test provider-gateway

# Run tests with coverage
npm run test:coverage
```

## 🛡️ Security Considerations

### Data Protection
- All medical records are encrypted with AES-256 encryption
- Private keys are never stored on-chain
- Zero-knowledge proofs for identity verification
- Regular security audits and penetration testing

### Access Control
- Multi-signature requirements for sensitive operations
- Time-limited access tokens with automatic expiration
- Role-based access control (RBAC) for different provider types
- Real-time monitoring and anomaly detection

### Privacy Compliance
- HIPAA-compliant data handling procedures
- GDPR right-to-be-forgotten implementation
- Anonymous usage analytics
- Privacy-preserving data sharing protocols

## 📖 API Documentation

### Patient Vault Contract API

#### Store Medical Record
```clarity
(define-public (store-medical-record 
  (record-hash (buff 32))
  (record-type (string-ascii 50))
  (encryption-key (buff 33))
  (metadata (string-utf8 500))
))
```

#### Grant Access Permission
```clarity
(define-public (grant-access
  (provider principal)
  (record-type (string-ascii 50))
  (access-level uint)
  (expiry-block uint)
))
```

### Provider Gateway Contract API

#### Request Data Access
```clarity  
(define-public (request-access
  (patient principal)
  (record-type (string-ascii 50))
  (justification (string-utf8 200))
  (urgency-level uint)
))
```

#### Emergency Override
```clarity
(define-public (emergency-override
  (patient principal)
  (provider principal)
  (emergency-type (string-ascii 50))
  (override-reason (string-utf8 300))
))
```

## 🚢 Deployment

### Testnet Deployment
```bash
# Configure testnet settings
clarinet deployments generate --mainnet

# Deploy to Stacks testnet
clarinet deployments apply -e testnet
```

### Mainnet Deployment
```bash
# Configure mainnet settings  
clarinet deployments generate --mainnet

# Deploy to Stacks mainnet (requires STX tokens)
clarinet deployments apply -e mainnet
```

## 🤝 Contributing

We welcome contributions from the community! Please read our [Contributing Guidelines](CONTRIBUTING.md) before submitting pull requests.

### Development Process
1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Make your changes and add tests
4. Run the test suite (`npm test`)
5. Commit your changes (`git commit -m 'Add amazing feature'`)
6. Push to the branch (`git push origin feature/amazing-feature`)
7. Open a Pull Request

## 📄 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## 📞 Support & Community

- **Documentation**: [docs.medicalvault.io](https://docs.medicalvault.io)
- **Discord**: [Join our community](https://discord.gg/medicalvault)
- **Twitter**: [@MedicalVault](https://twitter.com/medicalvault)
- **Email**: support@medicalvault.io

## 🗺️ Roadmap

### Phase 1 - Core Platform (Current)
- [x] Patient vault smart contract
- [x] Provider gateway smart contract  
- [x] Basic access control system
- [x] Emergency override protocols

### Phase 2 - Enhanced Features (Q1 2025)
- [ ] Mobile application for patients
- [ ] Provider dashboard and portal
- [ ] Integration with major EHR systems
- [ ] Advanced analytics and reporting

### Phase 3 - Ecosystem Expansion (Q2 2025)
- [ ] Insurance company integrations
- [ ] Pharmacy network connections
- [ ] Telemedicine platform support
- [ ] AI-powered health insights

### Phase 4 - Global Scale (Q3-Q4 2025)
- [ ] Multi-chain deployment
- [ ] International compliance (EU, APAC)
- [ ] Research data monetization platform
- [ ] Decentralized identity integration

## 📊 Metrics & Analytics

The platform tracks key metrics to ensure optimal performance and user experience:

- **Data Access Speed**: Average time for authorized data retrieval
- **Security Incidents**: Real-time monitoring of unauthorized access attempts  
- **User Adoption**: Patient and provider onboarding and engagement metrics
- **Compliance Score**: Automated compliance monitoring and scoring

---

**Built with ❤️ using Stacks blockchain technology**

*Empowering patients with true ownership of their medical data*