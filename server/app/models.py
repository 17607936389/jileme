from __future__ import annotations

from dataclasses import dataclass
from datetime import datetime


@dataclass(slots=True)
class TransactionRecord:
    id: str
    device_id: str
    source: str
    payment_channel: str
    merchant_name: str
    category: str
    amount: float
    occurred_at: datetime
    original_text: str | None = None
    package_name: str | None = None
    created_at: datetime | None = None
