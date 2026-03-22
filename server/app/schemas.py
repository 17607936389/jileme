from __future__ import annotations

from datetime import datetime

from pydantic import BaseModel, Field


class IngestTransactionRequest(BaseModel):
    id: str | None = None
    device_id: str | None = Field(default=None, min_length=8, max_length=80)
    source: str = Field(..., min_length=2, max_length=80)
    payment_channel: str | None = Field(default=None, max_length=40)
    merchant_name: str = Field(..., min_length=1, max_length=120)
    amount: float = Field(..., gt=0)
    occurred_at: datetime
    original_text: str | None = Field(default=None, max_length=500)
    package_name: str | None = Field(default=None, max_length=120)
    category: str | None = Field(default=None, max_length=40)


class TransactionResponse(BaseModel):
    id: str
    source: str
    payment_channel: str
    merchant_name: str
    category: str
    amount: float
    occurred_at: datetime
    original_text: str | None = None
    package_name: str | None = None
    created_at: datetime


class TransactionListResponse(BaseModel):
    items: list[TransactionResponse]
    total: int


class SummaryTotals(BaseModel):
    today: float
    month: float
    year: float
    lifetime: float


class ChartPoint(BaseModel):
    label: str
    amount: float


class CategorySlice(BaseModel):
    category: str
    amount: float
    percentage: float


class SummaryResponse(BaseModel):
    totals: SummaryTotals
    daily_trend: list[ChartPoint]
    monthly_trend: list[ChartPoint]
    category_breakdown: list[CategorySlice]
    recent_transactions: list[TransactionResponse]
