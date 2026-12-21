import hashlib
import uuid


def generate_hash(data: str) -> str:
    return hashlib.sha256(data.encode()).hexdigest()


def register_product(product_id: str):
    return {
        "status": "success",
        "transaction_hash": "0x" + uuid.uuid4().hex,
        "product_hash": generate_hash(product_id)
    }


def record_event(product_id: str, event_data: str):
    return {
        "status": "success",
        "transaction_hash": "0x" + uuid.uuid4().hex,
        "event_hash": generate_hash(product_id + event_data)
    }


def verify_product(product_id: str, stored_hash: str):
    calculated_hash = generate_hash(product_id)

    return {
        "verified": calculated_hash == stored_hash,
        "product_hash": calculated_hash
    }