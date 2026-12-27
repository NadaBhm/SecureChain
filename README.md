# SecureChain

Product authenticity and supply-chain traceability: Flutter app, FastAPI backend, PostgreSQL,
Solidity smart contract. The database holds readable records; the blockchain holds their hashes.
Verification recomputes the hashes, so edited, added or deleted records are detected.

## Contents
- [How it works](#how-it-works)
- [Features](#features)
- [User roles](#user-roles)
- [Project structure](#project-structure)
- [Requirements](#requirements)
- [Run](#run-powershell-from-the-repository-root)
- [Using the app](#using-the-app)
- [API endpoints](#api-endpoints)
- [Tests](#tests)
- [Tamper demonstration](#tamper-demonstration)
- [Troubleshooting](#troubleshooting)
- [Limitations](#limitations)
- [Team](#team)

## How it works

```
 ┌──────────────┐   HTTP / JSON   ┌───────────────┐   full records     ┌──────────────┐
 │ Flutter app  │ ──────────────► │ FastAPI       │ ─────────────────► │ PostgreSQL   │
 │ (Android)    │ ◄────────────── │ backend       │                    └──────────────┘
 └──────────────┘                 │               │   hashes only      ┌──────────────┐
                                  │               │ ─────────────────► │ SecureChain  │
                                  └───────┬───────┘   (Web3.py)        │ smart        │
                                          │                            │ contract     │
                                          ▼ optional                   └──────────────┘
                                   Anthropic API (assistant)
```

1. **Registering.** When a manufacturer registers a product, the backend saves it in PostgreSQL,
   computes a Keccak-256 hash of its fields (id, name, description, manufacturer) and stores the
   hash on-chain with `registerProduct`.
2. **Tracking.** Each supply-chain event (id, product, type, location, description, timestamp) is
   saved in PostgreSQL and its hash is appended on-chain with `addSupplyEvent`.
3. **Verifying.** `GET /products/{id}/verify` reads the current rows from PostgreSQL, recomputes
   every hash and compares them with the hashes stored in the contract:

| Status | Meaning |
|---|---|
| `VERIFIED` | The product hash and all event hashes match the blockchain |
| `TAMPERED` | A record was edited, added or deleted in the database after being recorded |
| `NOT_FOUND` | The product was never registered on the current chain |
| `UNABLE_TO_VERIFY` | The blockchain cannot be reached |

The database can still be changed, but not without the change being detected. The blockchain stores
only hashes, so no product details are published on-chain.

## Features
- Registration and login with roles: manufacturer, supply_chain, consumer
- Product registration and supply-chain events, recorded on-chain
- QR generation and scanning
- Verification: VERIFIED, TAMPERED, NOT_FOUND, UNABLE_TO_VERIFY
- PDF traceability report
- Assistant answering from product records (needs an Anthropic API key; otherwise lists the records)

## User roles
| Role | Who | Can do |
|---|---|---|
| `manufacturer` | Factories, producers | Register products, add events, view and verify products |
| `supply_chain` | Suppliers, carriers, distributors, shops | Add events to products, view and verify products |
| `consumer` | Buyers | Scan, view and verify products, download the report, ask the assistant |

The role is chosen when registering in the app and is carried in the JWT access token. The backend
enforces it on every write. On-chain, the contract uses OpenZeppelin `AccessControl`
(`MANUFACTURER_ROLE`, `SUPPLY_CHAIN_ROLE`); the deploying account (the backend signer) receives
both roles.

Supply-chain stages: `MANUFACTURING` → `SUPPLIER` → `TRANSPORTATION` → `DISTRIBUTION`.

## Project structure
```text
SecureChain/
├── backend/                   FastAPI backend (Python)
│   ├── app/
│   │   ├── main.py            App entry point, routers, table creation
│   │   ├── auth.py            Register, login, JWT, role checks
│   │   ├── security.py        Password hashing (bcrypt)
│   │   ├── database.py        SQLAlchemy engine and session
│   │   ├── models.py          Tables: users, products, supply_events
│   │   ├── schemas.py         Request and response models (Pydantic)
│   │   ├── products.py        Product endpoints, verification, QR
│   │   ├── events.py          Supply-chain event endpoints
│   │   ├── blockchain_service.py  Hashing, Web3 transactions, verification
│   │   ├── qr_service.py      QR code generation
│   │   ├── reports.py         PDF traceability report (ReportLab)
│   │   ├── chatbot.py         Assistant endpoint
│   │   └── SecureChain.abi.json  Contract ABI (written by the deploy script)
│   ├── requirements.txt
│   └── .env.example           Configuration template
├── blockchain/                Smart contract (Hardhat 3)
│   ├── contracts/SecureChain.sol
│   ├── scripts/deploy.ts      Deploys the contract, writes deployment.json and the ABI
│   ├── test/SecureChain.js    Contract tests
│   └── hardhat.config.ts
└── mobile/                    Flutter app
    ├── lib/main.dart          Screens: login, home, products, product details, scanner, assistant
    ├── lib/services/api_service.dart  HTTP client for the backend
    └── test/widget_test.dart
```

## Requirements
Git, Node.js 22+, Python 3.12, PostgreSQL 16, Flutter SDK, Android Studio, and an Android phone or emulator.

## Run (PowerShell, from the repository root)
Create the database once: `CREATE DATABASE securechain;`

**Terminal 1, blockchain** (keep open):

    cd blockchain
    npm ci
    npx hardhat node

**Terminal 2, deploy** (again after every restart of terminal 1):

    cd blockchain
    npx hardhat run scripts/deploy.ts --network localhost

**Terminal 3, backend:**

    cd backend
    python -m venv .venv
    .\.venv\Scripts\Activate.ps1
    pip install -r requirements.txt
    copy .env.example .env    # first time only, then edit it
    uvicorn app.main:app --reload --host 0.0.0.0

`.env` values: `DATABASE_URL` (your postgres password), `JWT_SECRET_KEY` (any long text),
`BLOCKCHAIN_RPC_URL=http://127.0.0.1:8545`, `CONTRACT_ADDRESS` (printed by terminal 2),
`BACKEND_SIGNER_PRIVATE_KEY` (Account #0 key printed by terminal 1, local use only),
`LLM_API_KEY` (optional), `LLM_MODEL=claude-haiku-5-5`.

The backend reads `.env` only at startup: restart it after editing the file. Tables are created
automatically on the first start. Check that it runs at http://127.0.0.1:8000/health.

**Terminal 4, app:**

    cd mobile
    flutter pub get
    flutter run

On a physical phone (same Wi-Fi, firewall allowing port 8000), use your computer's IPv4 from `ipconfig`:

    flutter run --dart-define=API_URL=http://192.168.1.10:8000

## Using the app
The database starts empty. Register one account per role (Register on the login screen, then
choose the role), for example:

| Email | Role |
|---|---|
| `factory@example.com` | manufacturer |
| `transport@example.com` | supply_chain |
| `buyer@example.com` | consumer |

Then follow a product through the chain:
1. **Manufacturer:** register a product (name, description and origin), open it and add a
   `MANUFACTURING` event. The product shows `VERIFIED` and its transaction hash.
2. **Supply chain:** open the same product and add `SUPPLIER`, `TRANSPORTATION` and
   `DISTRIBUTION` events, each with a location.
3. **Consumer:** scan the product's QR code (or open it from the list), check the timeline and
   the `VERIFIED` status, download the PDF report and ask the assistant a question.

To scan with an emulator, set its back camera to your webcam (Device Manager → Edit → Advanced
settings → Camera → Back: Webcam0). A product's QR code is available at
`GET /products/{product_id}/qr`.

## API endpoints
Interactive documentation: http://127.0.0.1:8000/docs

| Method | Endpoint | Access | Description |
|---|---|---|---|
| GET | `/` | Public | Welcome message |
| GET | `/health` | Public | Health check |
| POST | `/auth/register` | Public | Create an account (name, email, password, role) |
| POST | `/auth/login` | Public | Log in (form fields `username`, `password`), returns a JWT |
| POST | `/products/` | Manufacturer | Register a product (database and blockchain) |
| GET | `/products/` | Public | List products |
| GET | `/products/{product_id}` | Public | Product details |
| GET | `/products/{product_id}/verify` | Public | Compare the records with the blockchain |
| GET | `/products/{product_id}/qr` | Public | QR code image |
| GET | `/products/{product_id}/report` | Public | PDF traceability report |
| POST | `/products/{product_id}/events` | Manufacturer, supply chain | Add an event (database and blockchain) |
| GET | `/products/{product_id}/events` | Public | Event history |
| POST | `/chatbot` | Public | Ask the assistant about a product |

Protected endpoints expect the header `Authorization: Bearer <token>`. Tokens expire after 30 minutes.

## Tests
    cd blockchain
    npx hardhat test
    cd ../mobile
    flutter test

API documentation: http://127.0.0.1:8000/docs

## Tamper demonstration
In pgAdmin, then press "Refresh and verify again" in the app:

    UPDATE supply_events SET location = 'Fake' WHERE event_type = 'TRANSPORTATION';

Every product with a `TRANSPORTATION` event now shows `TAMPERED`. To change a single product,
add `AND product_id = '<product id>'`. Setting the original value back makes it `VERIFIED` again,
because the record matches its on-chain hash again.

## Troubleshooting
| Problem | Fix |
|---|---|
| `Cannot reach blockchain` when adding a product | Check that terminal 1 is running and that `CONTRACT_ADDRESS` and `BACKEND_SIGNER_PRIVATE_KEY` in `.env` hold real values, then restart the backend |
| Products show `NOT_FOUND` | The local chain was restarted: deploy again, update `CONTRACT_ADDRESS`, restart the backend and register new products |
| `Connection refused` in the app | The backend is not running, or a physical phone needs `--dart-define=API_URL=...` |
| `ModuleNotFoundError: web3` | Run `pip install -r requirements.txt` inside the activated `.venv` |
| Registration fails with a `.test` or `.local` email | Use a regular domain such as `example.com`; reserved domains are rejected |
| Black screen on the Android emulator | Run `flutter run --enable-software-rendering`, or set the emulator's graphics to Software |
| Emulator closes when starting | Free disk space: an emulator needs several GB |

## Limitations
- Verification covers record integrity, not the physical item; a QR code can be copied.
- The backend signs all transactions with one key.
- Any manufacturer or supply-chain account can add events to any product.
- Anyone can choose any role when registering; a real deployment would have an administrator approve
  manufacturer and supply-chain accounts.
- Records cannot be corrected: a wrong event stays on-chain, and deleting it from the database
  makes the product `TAMPERED`.
- Local development over HTTP; Polygon Amoy deployment needs your own wallet and RPC URL
  (`npx hardhat keystore set AMOY_RPC_URL`, `AMOY_PRIVATE_KEY`, then deploy with `--network amoy`).
- Restarting the local chain erases it: register new products afterwards.

## Team
Person 1: smart contract, blockchain integration, verification, PDF report.
Person 2: database, API, authentication, mobile app, QR, assistant.
