from pydantic import BaseModel, EmailStr
from typing import Optional
from uuid import UUID
from datetime import datetime


# USER SCHEMAS

class UserCreate(BaseModel):
    name: str
    email: EmailStr
    password: str
    role: str


class UserResponse(BaseModel):
    id: UUID
    name: str
    email: EmailStr
    role: str
    created_at: datetime

    model_config = {"from_attributes": True}


# PRODUCT SCHEMAS

class ProductCreate(BaseModel):
    name: str
    description: Optional[str] = None


class ProductResponse(BaseModel):
    id: UUID
    name: str
    description: Optional[str]
    manufacturer_id: UUID
    blockchain_tx: Optional[str] = None
    product_hash: Optional[str] = None
    created_at: datetime

    model_config = {"from_attributes": True}


# SUPPLY EVENT SCHEMAS

class SupplyEventCreate(BaseModel):
    event_type: str
    location: Optional[str] = None
    description: Optional[str] = None


class SupplyEventResponse(BaseModel):
    id: UUID
    product_id: UUID
    event_type: str
    location: Optional[str]
    description: Optional[str]
    blockchain_tx: Optional[str] = None
    event_hash: Optional[str] = None
    created_at: datetime

    model_config = {"from_attributes": True}