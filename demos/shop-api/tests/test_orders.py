from shop.app import app
from shop.orders import Item, order_total


def test_total():
    assert order_total([Item("mug", 1200, quantity=2)]) == 2400


def test_discount():
    assert order_total([Item("mug", 1200)], code="SAVE25") == 900


def test_discount_ignores_case_and_spaces():
    assert order_total([Item("mug", 1200)], code=" save10 ") == 1080


def test_create_order():
    order = {"items": [{"name": "mug", "price_cents": 1200}], "code": "SAVE10"}
    response = app.test_client().post("/orders", json=order)
    assert response.status_code == 200
    assert response.json == {
        "total_cents": 1080,
        "receipt": ["1 x mug", "Total: $10.80"],
    }
