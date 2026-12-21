from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session
from typing import List

from app.database import get_db
from app.models import Product, User
from app.schemas import ProductCreate, ProductResponse
from app.auth import require_role
from app.blockchain_service import register_product
from app.blockchain_service import verify_product
from fastapi.responses import StreamingResponse
from app.qr_service import generate_product_qr

router = APIRouter(prefix="/products", tags=["Products"])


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
    db.commit()
    db.refresh(new_product)

    # Simulate blockchain registration
    blockchain_result = register_product(str(new_product.id))

    new_product.blockchain_tx = blockchain_result["transaction_hash"]
    new_product.product_hash = blockchain_result["product_hash"]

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

# Verify product authenticity
@router.get("/{product_id}/verify")
def verify_product_authenticity(
    product_id: str,
    db: Session = Depends(get_db)
):
    product = db.query(Product).filter(
        Product.id == product_id
    ).first()

    if not product:
        raise HTTPException(status_code=404, detail="Product not found")

    if not product.product_hash:
        raise HTTPException(
            status_code=400,
            detail="Product has no blockchain record"
        )

    result = verify_product(
        str(product.id),
        product.product_hash
    )

    return {
        "product_id": str(product.id),
        "product_name": product.name,
        "verified": result["verified"],
        "message": (
            "Product is authentic"
            if result["verified"]
            else "Product verification failed"
        )
    }

# Generate a QR code for a product
@router.get("/{product_id}/qr")
def get_product_qr(product_id: str, db: Session = Depends(get_db)):
    product = db.query(Product).filter(Product.id == product_id).first()

    if not product:
        raise HTTPException(status_code=404, detail="Product not found")

    image = generate_product_qr(str(product.id))

    return StreamingResponse(image, media_type="image/png")