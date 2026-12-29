from flask import Flask, request

from shop.orders import Item, build_receipt, order_total

app = Flask(__name__)


@app.post("/orders")
def create_order():
    data = request.get_json()
    items = [Item(**item) for item in data["items"]]
    total = order_total(items, data.get("code"))
    return {"total_cents": total, "receipt": build_receipt(items, total)}
