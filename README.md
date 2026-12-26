# SecureChain

Product authenticity and supply-chain traceability: Flutter app, FastAPI backend, PostgreSQL,
Solidity smart contract. The database holds readable records; the blockchain holds their hashes.
Verification recomputes the hashes, so edited, added or deleted records are detected.

## Features
- Registration and login with roles: manufacturer, supply_chain, consumer
- Product registration and supply-chain events, recorded on-chain
- QR generation and scanning
- Verification: VERIFIED, TAMPERED, NOT_FOUND, UNABLE_TO_VERIFY
- PDF traceability report
- Assistant answering from product records (needs an Anthropic API key; otherwise lists the records)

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

**Terminal 4, app:**

    cd mobile
    flutter pub get
    flutter run

On a physical phone (same Wi-Fi, firewall allowing port 8000), use your computer's IPv4 from `ipconfig`:

    flutter run --dart-define=API_URL=http://192.168.1.10:8000

## Tests
    cd blockchain
    npx hardhat test
    cd ../mobile
    flutter test

API documentation: http://127.0.0.1:8000/docs

## Tamper demonstration
In pgAdmin, then press "Refresh and verify again" in the app:

    UPDATE supply_events SET location = 'Fake' WHERE event_type = 'TRANSPORTATION';

## Limitations
- Verification covers record integrity, not the physical item; a QR code can be copied.
- The backend signs all transactions with one key.
- Any manufacturer or supply-chain account can add events to any product.
- Local development over HTTP; Polygon Amoy deployment needs your own wallet and RPC URL
  (`npx hardhat keystore set AMOY_RPC_URL`, `AMOY_PRIVATE_KEY`, then deploy with `--network amoy`).
- Restarting the local chain erases it: register new products afterwards.

## Team
Person 1: smart contract, blockchain integration, verification, PDF report.
Person 2: database, API, authentication, mobile app, QR, assistant.
