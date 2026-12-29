from shop.discounts import find_discount
from dataclasses import dataclass

@dataclass(frozen=True)
class Item:
    name: str
    price_cents: int
    quantity: int = 1

def order_total(items: list[Item], code: str | None = None) -> int:
    total = sum(item.price_cents * item.quantity for item in items)
    if code:
        discount = find_discount(code)
        total -= total * discount.percent // 100
    return total

def build_receipt(items: list[Item], total: int, lines: list[str] = []) -> list[str]:
    for item in items:
        lines.append(f'{item.quantity} x {item.name}')
    return lines + [f'Total: ${total / 100:.2f}']
