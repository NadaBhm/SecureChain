from io import BytesIO
from xml.sax.saxutils import escape

from fastapi import APIRouter, Depends
from fastapi.responses import StreamingResponse
from reportlab.lib.styles import getSampleStyleSheet
from reportlab.platypus import Paragraph, SimpleDocTemplate
from sqlalchemy.orm import Session

from app.blockchain_service import verify_product
from app.database import get_db
from app.products import find_product

router = APIRouter(prefix="/products", tags=["Reports"])


def build_report(product, events, check) -> BytesIO:
    styles = getSampleStyleSheet()
    story = []

    def add(text, style="BodyText"):
        story.append(Paragraph(escape(str(text)), styles[style]))

    add("SecureChain Traceability Report", "Title")
    add(f"Generated: {check['checked_at']}")
    add(f"Product: {product.name}")
    add(f"Product ID: {product.id}")
    add(f"Description: {product.description or 'Not recorded'}")
    add(f"Manufacturer: {product.manufacturer.name}")
    add(f"Verification status: {check['status']}", "Heading2")
    add(f"Chain ID: {check['chain_id'] or 'Unavailable'}")
    add(f"Contract: {check['contract_address']}")
    add(f"Registration transaction: {product.blockchain_tx or 'None'}")
    add("Supply-chain history", "Heading2")
    if not events:
        add("No events recorded.")
    for number, event in enumerate(events, 1):
        add(f"{number}. {event.event_type} | {event.location or 'Location not recorded'} "
            f"| {event.created_at:%Y-%m-%d %H:%M %Z}")
        add(event.description or "No description")
        add(f"Transaction: {event.blockchain_tx or 'None'}")
    add("Limitations", "Heading2")
    add("This report compares recorded data with blockchain commitments. It does not "
        "prove the physical origin, condition or authenticity of the item.", "Italic")

    buffer = BytesIO()
    SimpleDocTemplate(buffer).build(story)
    buffer.seek(0)
    return buffer


@router.get("/{product_id}/report")
def get_report(product_id: str, db: Session = Depends(get_db)):
    product = find_product(db, product_id)
    events = sorted(product.events, key=lambda e: e.created_at)
    pdf = build_report(product, events, verify_product(product, events))
    return StreamingResponse(pdf, media_type="application/pdf", headers={
        "Content-Disposition": f'attachment; filename="report-{product.id}.pdf"'})
