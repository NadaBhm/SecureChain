"""Web3 service: writes hashes on-chain and checks database records against them."""
import json
import os
import threading
from datetime import datetime, timezone
from pathlib import Path

from dotenv import load_dotenv
from web3 import Web3
from web3.middleware import ExtraDataToPOAMiddleware

load_dotenv()

ABI_PATH = Path(__file__).with_name("SecureChain.abi.json")
_send_lock = threading.Lock()  # one transaction at a time, so nonces never collide


class BlockchainError(Exception):
    pass


def _connect():
    try:
        w3 = Web3(Web3.HTTPProvider(os.environ["BLOCKCHAIN_RPC_URL"],
                                    request_kwargs={"timeout": 20}))
        w3.middleware_onion.inject(ExtraDataToPOAMiddleware, layer=0)  # needed on Polygon
        address = Web3.to_checksum_address(os.environ["CONTRACT_ADDRESS"])
        if not w3.eth.get_code(address):
            raise BlockchainError("No contract at CONTRACT_ADDRESS")
        abi = json.loads(ABI_PATH.read_text(encoding="utf-8"))
        return w3, w3.eth.contract(address=address, abi=abi)
    except BlockchainError:
        raise
    except Exception as exc:
        raise BlockchainError(f"Cannot reach blockchain: {type(exc).__name__}") from exc


def _hash(data: dict) -> bytes:
    text = json.dumps(data, sort_keys=True, separators=(",", ":"), ensure_ascii=False)
    return Web3.keccak(text=text)


def _product_id(product_id) -> bytes:
    return Web3.keccak(text=str(product_id))


def product_hash(product) -> bytes:
    return _hash({
        "id": str(product.id),
        "name": product.name,
        "description": product.description,
        "manufacturer_id": str(product.manufacturer_id),
    })


def event_hash(event) -> bytes:
    created: datetime = event.created_at
    return _hash({
        "id": str(event.id),
        "product_id": str(event.product_id),
        "event_type": event.event_type,
        "location": event.location,
        "description": event.description,
        "created_at": created.astimezone(timezone.utc).isoformat(),
    })


def _send(function_name: str, *args) -> str:
    w3, contract = _connect()
    try:
        account = w3.eth.account.from_key(os.environ["BACKEND_SIGNER_PRIVATE_KEY"])
        with _send_lock:
            tx = getattr(contract.functions, function_name)(*args).build_transaction({
                "from": account.address,
                "nonce": w3.eth.get_transaction_count(account.address, "pending"),
            })
            signed = account.sign_transaction(tx)
            tx_hash = w3.eth.send_raw_transaction(signed.raw_transaction)
            receipt = w3.eth.wait_for_transaction_receipt(tx_hash, timeout=120)
    except Exception as exc:
        raise BlockchainError(f"Transaction failed: {type(exc).__name__}") from exc
    if receipt["status"] != 1:
        raise BlockchainError("Transaction reverted")
    return Web3.to_hex(tx_hash)


def register_product(product) -> dict:
    digest = product_hash(product)
    tx = _send("registerProduct", _product_id(product.id), digest)
    return {"transaction_hash": tx, "product_hash": digest.hex()}


def record_event(event) -> dict:
    digest = event_hash(event)
    tx = _send("addSupplyEvent", _product_id(event.product_id), digest)
    return {"transaction_hash": tx, "event_hash": digest.hex()}


def verify_product(product, events) -> dict:
    result = {
        "status": "UNABLE_TO_VERIFY",
        "product_hash_match": None,
        "event_hashes_match": None,
        "chain_id": None,
        "contract_address": os.getenv("CONTRACT_ADDRESS"),
        "checked_at": datetime.now(timezone.utc).isoformat(),
    }
    try:
        w3, contract = _connect()
        result["chain_id"] = w3.eth.chain_id
        pid = _product_id(product.id)
        # Product(metadataHash, manufacturer, registeredAt, exists)
        on_chain = contract.functions.getProduct(pid).call()
        count = contract.functions.getEventCount(pid).call()
        chain_events = [contract.functions.getSupplyEvent(pid, i).call()[0]
                        for i in range(count)]
    except Exception as exc:
        if "Unknown product" in str(exc):
            result["status"] = "NOT_FOUND"
        return result

    result["product_hash_match"] = on_chain[0] == product_hash(product)
    # Recomputed from the current rows: detects edited, added and deleted events.
    result["event_hashes_match"] = sorted(chain_events) == sorted(map(event_hash, events))
    ok = result["product_hash_match"] and result["event_hashes_match"]
    result["status"] = "VERIFIED" if ok else "TAMPERED"
    return result
