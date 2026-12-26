from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session
from typing import List

from app.database import get_db
from app.models import Product, SupplyEvent, User
from app.schemas import SupplyEventCreate, SupplyEventResponse
from app.auth import require_role
from app.blockchain_service import BlockchainError, record_event

router = APIRouter(prefix="/products", tags=["Supply Chain Events"])


# Add a supply-chain event
@router.post("/{product_id}/events", response_model=SupplyEventResponse)
def add_event(
    product_id: str,
    event: SupplyEventCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(
        require_role("manufacturer", "supply_chain")
    )
):
    product = db.query(Product).filter(
        Product.id == product_id
    ).first()

    if not product:
        raise HTTPException(status_code=404, detail="Product not found")

    new_event = SupplyEvent(
        product_id=product.id,
        event_type=event.event_type,
        location=event.location,
        description=event.description
    )

    db.add(new_event)
    db.flush()
    db.refresh(new_event)  # loads created_at, which is part of the hash

    try:
        chain = record_event(new_event)
    except BlockchainError as exc:
        db.rollback()
        raise HTTPException(status_code=503, detail=str(exc))

    new_event.blockchain_tx = chain["transaction_hash"]
    new_event.event_hash = chain["event_hash"]

    db.commit()
    db.refresh(new_event)

    return new_event


# Get product event history
@router.get("/{product_id}/events", response_model=List[SupplyEventResponse])
def get_product_events(
    product_id: str,
    db: Session = Depends(get_db)
):
    product = db.query(Product).filter(
        Product.id == product_id
    ).first()

    if not product:
        raise HTTPException(status_code=404, detail="Product not found")

    return db.query(SupplyEvent).filter(
        SupplyEvent.product_id == product.id
    ).order_by(SupplyEvent.created_at.asc()).all()