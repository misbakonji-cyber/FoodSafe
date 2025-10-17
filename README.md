
## Overview

FoodSafe is a blockchain-based smart contract system built on Stacks that automates the redistribution of excess food from restaurants, grocery stores, and food producers to verified charities and food banks. The system creates transparency, accountability, and efficiency in food donation processes while reducing food waste.

## Key Features

### 🏪 **Donor Management**
- Register food businesses (restaurants, grocery stores, producers)
- Track donation history and impact metrics
- Maintain donor reputation scores
- Handle multiple donation types and categories

### 🏛️ **Charity Registry**
- Verified charity registration system
- Capacity tracking and requirements matching
- Location-based charity discovery
- Impact reporting and transparency

### 📦 **Food Donation Tracking**
- Record food donations with detailed metadata
- Expiry date management and urgency classification
- Quantity tracking and pickup logistics
- Donation status lifecycle management

### 🔍 **Transparency & Accountability**
- Immutable donation records on blockchain
- Public impact metrics and statistics
- Donor and charity performance tracking
- Community verification mechanisms

## Smart Contracts Architecture

### 1. **Food Donations Contract** (`food-donations.clar`)
The main contract handling all food donation operations:

**Core Functions:**
- `register-donor`: Register food businesses as donors
- `create-donation`: Create new food donation listings
- `claim-donation`: Allow charities to claim available donations
- `complete-donation`: Mark donations as successfully transferred
- `get-available-donations`: Query system for available donations
- `get-donation-details`: Retrieve detailed donation information

**Data Structures:**
- Donor profiles with business details and performance metrics
- Donation records with food details, quantities, and logistics
- Donation status tracking (available, claimed, completed, expired)

### 2. **Charity Registry Contract** (`charity-registry.clar`)
Manages charity registration and verification:

**Core Functions:**
- `register-charity`: Register new charitable organizations
- `verify-charity`: Admin function to verify charity legitimacy
- `update-capacity`: Allow charities to update their current capacity
- `get-verified-charities`: List all verified charitable organizations
- `get-charity-details`: Retrieve detailed charity information

**Data Structures:**
- Charity profiles with contact information and capabilities
- Verification status and capacity tracking
- Location and service area information

## Technical Implementation

### Blockchain Platform
- **Network**: Stacks Blockchain
- **Language**: Clarity Smart Contract Language
- **Testing Framework**: Clarinet

### Data Types Used
- `principal`: For user and contract addresses
- `uint`: For quantities, timestamps, and numeric IDs
- `bool`: For status flags and verification states
- `string-ascii`: For names, descriptions, and metadata
- `optional`: For nullable values and safe data retrieval
- `tuple`: For structured data objects

### Security Features
- Access control mechanisms for admin functions
- Input validation for all user-provided data
- Safe arithmetic operations to prevent overflows
- Immutable donation records for accountability

## Getting Started

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Stacks wallet for transaction signing
- Node.js for testing framework

### Installation
1. Clone this repository
2. Install dependencies:
   ```bash
   npm install
   ```
3. Run contract validation:
   ```bash
   clarinet check
   ```
4. Execute tests:
   ```bash
   clarinet test
   ```

### Usage Example

#### For Food Donors (Restaurants/Stores):
1. Register as a donor in the system
2. Create donation listings with food details
3. Monitor donation status and completion
4. Track impact metrics and donation history

#### For Charities:
1. Register and await verification
2. Browse available food donations
3. Claim donations that match capacity/needs
4. Update capacity and requirements regularly

#### For Administrators:
1. Verify charity registrations
2. Monitor system health and usage
3. Generate impact reports and analytics

## Impact Metrics

The system tracks several key performance indicators:
- **Total Food Donated**: Weight/quantity of food redistributed
- **Waste Reduction**: Environmental impact calculations
- **Meals Provided**: Estimated meals created from donations
- **Active Participants**: Number of donors and charities using the system
- **Geographic Coverage**: Areas served by the redistribution network

## Development Roadmap

### Phase 1 (Current) ✅
- Core smart contracts implementation
- Basic donor and charity registration
- Simple donation creation and claiming

### Phase 2 (Planned)
- Mobile application interface
- Real-time notification system
- Advanced matching algorithms
- Integration with existing food bank systems

### Phase 3 (Future)
- IoT integration for automated inventory tracking
- Machine learning for demand prediction
- Carbon footprint tracking and reporting
- Multi-chain deployment support

## Contributing

We welcome contributions to improve the FoodSafe system:
1. Fork the repository
2. Create a feature branch
3. Submit a pull request with detailed description
4. Ensure all tests pass and code follows standards

## License

This project is open source and available under the MIT License.

## Contact & Support

For questions, support, or partnership opportunities:
- GitHub Issues: Report bugs and feature requests
- Community Discord: Join discussions and get help
- Email: foodsafe@example.com

---

**Together, we can create a more efficient and equitable food distribution system that benefits both businesses and communities while reducing environmental waste.**