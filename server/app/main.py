from __future__ import annotations

import logging

from fastapi import FastAPI, Header
from fastapi.middleware.cors import CORSMiddleware

from .classifier import (
    build_transaction_signature,
    classify_merchant,
    infer_payment_channel,
)
from .database import (
    DB_PATH,
    build_summary,
    get_database_status,
    init_db,
    list_transactions,
    normalize_device_id,
    save_transaction,
)
from .models import TransactionRecord
from .schemas import (
    IngestTransactionRequest,
    SummaryResponse,
    TransactionListResponse,
    TransactionResponse,
)

logger = logging.getLogger("auto_bookkeeping.api")


app = FastAPI(
    title="Auto Bookkeeping API",
    version="1.0.0",
    summary="Payment-ingestion and analytics backend for the mobile bookkeeping app.",
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


@app.on_event("startup")
def on_startup() -> None:
    logging.basicConfig(
        level=logging.INFO,
        format="%(asctime)s %(levelname)s [%(name)s] %(message)s",
    )
    init_db()
    logger.info("Database initialized at %s", DB_PATH)


def _serialize_transaction(record: TransactionRecord) -> TransactionResponse:
    return TransactionResponse(
        id=record.id,
        source=record.source,
        payment_channel=record.payment_channel,
        merchant_name=record.merchant_name,
        category=record.category,
        amount=record.amount,
        occurred_at=record.occurred_at,
        original_text=record.original_text,
        package_name=record.package_name,
        created_at=record.created_at or record.occurred_at,
    )


def _resolve_device_id(
    x_installation_id: str | None,
    payload_device_id: str | None = None,
) -> str:
    return normalize_device_id(x_installation_id or payload_device_id)


@app.get("/health")
def health() -> dict[str, str]:
    return {"status": "ok"}


@app.get("/health/details")
def health_details(
    x_installation_id: str | None = Header(default=None, alias="X-Installation-Id"),
) -> dict[str, object]:
    device_id = _resolve_device_id(x_installation_id)
    status = get_database_status(device_id=device_id)
    latest_transaction = status["latest_transaction"]
    return {
        "status": "ok",
        "db_path": status["db_path"],
        "db_exists": status["db_exists"],
        "db_size_bytes": status["db_size_bytes"],
        "transaction_count": status["transaction_count"],
        "device_id": status["device_id"],
        "scoped_transaction_count": status["scoped_transaction_count"],
        "latest_transaction": None
        if latest_transaction is None
        else _serialize_transaction(latest_transaction),
    }


@app.post("/transactions/ingest", response_model=TransactionResponse, status_code=201)
def ingest_transaction(
    payload: IngestTransactionRequest,
    x_installation_id: str | None = Header(default=None, alias="X-Installation-Id"),
) -> TransactionResponse:
    device_id = _resolve_device_id(x_installation_id, payload.device_id)
    payment_channel = payload.payment_channel or infer_payment_channel(payload.package_name)
    category = payload.category or classify_merchant(
        merchant_name=payload.merchant_name,
        original_text=payload.original_text,
    )
    transaction_id = payload.id or build_transaction_signature(
        source=payload.source,
        payment_channel=payment_channel,
        merchant_name=payload.merchant_name,
        amount=payload.amount,
        occurred_at=payload.occurred_at,
    )

    saved_record = save_transaction(
        TransactionRecord(
            id=transaction_id,
            device_id=device_id,
            source=payload.source,
            payment_channel=payment_channel,
            merchant_name=payload.merchant_name,
            category=category,
            amount=payload.amount,
            occurred_at=payload.occurred_at,
            original_text=payload.original_text,
            package_name=payload.package_name,
        )
    )
    logger.info(
        "Ingested transaction device=%s id=%s channel=%s merchant=%s amount=%.2f package=%s occurred_at=%s",
        saved_record.device_id,
        saved_record.id,
        saved_record.payment_channel,
        saved_record.merchant_name,
        saved_record.amount,
        saved_record.package_name,
        saved_record.occurred_at.isoformat(),
    )
    return _serialize_transaction(saved_record)


@app.get("/transactions", response_model=TransactionListResponse)
def get_transactions(
    limit: int = 120,
    offset: int = 0,
    x_installation_id: str | None = Header(default=None, alias="X-Installation-Id"),
) -> TransactionListResponse:
    device_id = _resolve_device_id(x_installation_id)
    items, total = list_transactions(device_id=device_id, limit=limit, offset=offset)
    return TransactionListResponse(
        items=[_serialize_transaction(item) for item in items],
        total=total,
    )


@app.get("/summary", response_model=SummaryResponse)
def get_summary(
    x_installation_id: str | None = Header(default=None, alias="X-Installation-Id"),
) -> SummaryResponse:
    device_id = _resolve_device_id(x_installation_id)
    payload = build_summary(device_id=device_id)
    return SummaryResponse(
        totals=payload["totals"],
        daily_trend=payload["daily_trend"],
        monthly_trend=payload["monthly_trend"],
        category_breakdown=payload["category_breakdown"],
        recent_transactions=[_serialize_transaction(item) for item in payload["recent_transactions"]],
    )
