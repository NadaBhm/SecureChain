import uuid

from sqlalchemy import Column, String, DateTime, ForeignKey, Text
from sqlalchemy.dialects.postgresql import UUID
from sqlalchemy.orm import relationship
from sqlalchemy.sql import func

from app.database import Base


class User(Base):
    __tablename__ = "users"

    id = Column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    name = Column(String(100), nullable=False)
    email = Column(String(150), unique=True, nullable=False, index=True)
    hashed_password = Column(String(255), nullable=False)
    role = Column(String(50), nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    products = relationship("Product", back_populates="manufacturer")


class Product(Base):
    __tablename__ = "products"

    id = Column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    name = Column(String(150), nullable=False)
    description = Column(Text)
    manufacturer_id = Column(UUID(as_uuid=True), ForeignKey("users.id"), nullable=False)
    blockchain_tx = Column(String(100))
    product_hash = Column(String(64))
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    manufacturer = relationship("User", back_populates="products")
    events = relationship("SupplyEvent", back_populates="product")


class SupplyEvent(Base):
    __tablename__ = "supply_events"

    id = Column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    product_id = Column(UUID(as_uuid=True), ForeignKey("products.id"), nullable=False)
    event_type = Column(String(100), nullable=False)
    location = Column(String(200))
    description = Column(Text)
    blockchain_tx = Column(String(100))
    event_hash = Column(String(64))
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    product = relationship("Product", back_populates="events")