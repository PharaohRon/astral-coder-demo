"""Send three orders to the shop, the way real customers would."""

import logging

from shop.app import app

logging.disable(logging.CRITICAL)
client = app.test_client()


def order(who, name, **extra):
    body = {"items": [{"name": name, "price_cents": 1200}], **extra}
    response = client.post("/orders", json=body)
    result = response.json["receipt"] if response.status_code == 200 else response.text.strip()
    if response.status_code == 500:
        result = "the service crashed"
    print(f"{who}: {response.status_code} {result}")


order("Ana buys a mug", "mug")
order("Ben buys a hat", "hat")
order("Cy mistypes a discount code", "pen", code="SAVE1O")
