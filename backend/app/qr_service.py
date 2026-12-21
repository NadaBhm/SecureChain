import qrcode
from io import BytesIO


def generate_product_qr(product_id: str):
    qr = qrcode.make(
        f"http://localhost:8000/products/{product_id}"
    )

    image_buffer = BytesIO()
    qr.save(image_buffer, format="PNG")
    image_buffer.seek(0)

    return image_buffer