import json
from dataclasses import dataclass
from datetime import datetime

@dataclass(frozen=True)
class Discount:
    code: str
    percent: int

DISCOUNTS = {
    'SAVE10': Discount('SAVE10', 10),
    'SAVE25': Discount('SAVE25', 25),
}

def find_discount(code: str) -> Discount | None:
    return DISCOUNTS.get(code.strip().upper())
