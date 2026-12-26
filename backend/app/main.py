from fastapi import FastAPI
from app.auth import router as auth_router
from app.products import router as products_router
from app.events import router as events_router
from app.reports import router as reports_router
from app.chatbot import router as chatbot_router
from app.database import Base, engine

app = FastAPI(
    title="SecureChain API",
    description="Backend API for product authenticity and supply-chain traceability.",
    version="1.0.0"
)

# Register authentication routes
app.include_router(auth_router)
app.include_router(products_router)
app.include_router(events_router)
app.include_router(reports_router)
app.include_router(chatbot_router)

Base.metadata.create_all(engine)  # creates missing tables

@app.get("/")
def home():
    return {
        "message": "Welcome to SecureChain API!",
        "status": "running"
    }


@app.get("/health")
def health_check():
    return {
        "status": "healthy"
    }