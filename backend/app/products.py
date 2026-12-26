from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session
from typing import List

from app.database import get_db
from app.models import Product, User
from app.schemas import ProductCreate, ProductResponse
from app.auth import require_role
from app.blockchain_service import BlockchainError, register_product, verify_product
from uuid import UUID
from fastapi.responses import StreamingResponse
from app.qr_service import generate_product_qr

router = APIRouter(prefix="/products", tags=["Products"])


def find_product(db: Session, product_id: str) -> Product:
    try:
        product = db.get(Product, UUID(product_id))
    except ValueError:
        product = None
    if not product:
        raise HTTPException(status_code=404, detail="Product not found")
    return product


# Register a new product
@router.post("/", response_model=ProductResponse)
def create_product(
    product: ProductCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_role("manufacturer"))
):
    new_product = Product(
        name=product.name,
        description=product.description,
        manufacturer_id=current_user.id
    )

    db.add(new_product)
    db.flush()  # assigns the ID without saving yet

    try:
        chain = register_product(new_product)
    except BlockchainError as exc:
        db.rollback()
        raise HTTPException(status_code=503, detail=str(exc))

    new_product.blockchain_tx = chain["transaction_hash"]
    new_product.product_hash = chain["product_hash"]
    db.commit()
    db.refresh(new_product)
    return new_product


# Get all products
@router.get("/", response_model=List[ProductResponse])
def get_products(db: Session = Depends(get_db)):
    return db.query(Product).all()


# Get one product by ID
@router.get("/{product_id}", response_model=ProductResponse)
def get_product(product_id: str, db: Session = Depends(get_db)):
    product = db.query(Product).filter(
        Product.id == product_id
    ).first()

    if not product:
        raise HTTPException(status_code=404, detail="Product not found")

    return product

# Check database records against the blockchain
@router.get("/{product_id}/verify")
def verify_product_authenticity(product_id: str, db: Session = Depends(get_db)):
    product = find_product(db, product_id)
    return {"product_id": str(product.id), "product_name": product.name,
            **verify_product(product, product.events)}

# Generate a QR code for a product
@router.get("/{product_id}/qr")
def get_product_qr(product_id: str, db: Session = Depends(get_db)):
    product = db.query(Product).filter(Product.id == product_id).first()

    if not product:
        raise HTTPException(status_code=404, detail="Product not found")

    image = generate_product_qr(str(product.id))

    return StreamingResponse(image, media_type="image/png")