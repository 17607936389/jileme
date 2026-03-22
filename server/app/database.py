from __future__ import annotations

import os
import sqlite3
from collections import defaultdict
from datetime import date, datetime, timedelta, timezone
from pathlib import Path

from .models import TransactionRecord


CHINA_TZ = timezone(timedelta(hours=8))
BASE_DIR = Path(__file__).resolve().parent.parent
DB_PATH = Path(os.getenv("BOOKKEEPING_DB_PATH", BASE_DIR / "bookkeeping.db"))
LEGACY_DEVICE_ID = "legacy-global"


def normalize_device_id(value: str | None) -> str:
    normalized = (value or "").strip()
    return normalized or LEGACY_DEVICE_ID


def _ensure_timezone(value: datetime) -> datetime:
    if value.tzinfo is None:
        return value.replace(tzinfo=CHINA_TZ)
    return value.astimezone(CHINA_TZ)


def _build_row_key(device_id: str, transaction_id: str) -> str:
    return f"{device_id}:{transaction_id}"


def init_db() -> None:
    DB_PATH.parent.mkdir(parents=True, exist_ok=True)
    with sqlite3.connect(DB_PATH) as connection:
        connection.row_factory = sqlite3.Row
        if _table_exists(connection, "transactions"):
            columns = _table_columns(connection, "transactions")
            if {"row_key", "device_id", "id"}.issubset(columns):
                _create_indexes(connection)
            else:
                _migrate_transactions_table(connection)
        else:
            _create_transactions_table(connection)
            _create_indexes(connection)
        connection.commit()


def _table_exists(connection: sqlite3.Connection, table_name: str) -> bool:
    row = connection.execute(
        """
        SELECT 1
        FROM sqlite_master
        WHERE type = 'table' AND name = ?
        """,
        (table_name,),
    ).fetchone()
    return row is not None


def _table_columns(connection: sqlite3.Connection, table_name: str) -> set[str]:
    rows = connection.execute(f"PRAGMA table_info({table_name})").fetchall()
    return {row["name"] for row in rows}


def _create_transactions_table(connection: sqlite3.Connection) -> None:
    connection.execute(
        """
        CREATE TABLE IF NOT EXISTS transactions (
            row_key TEXT PRIMARY KEY,
            device_id TEXT NOT NULL,
            id TEXT NOT NULL,
            source TEXT NOT NULL,
            payment_channel TEXT NOT NULL,
            merchant_name TEXT NOT NULL,
            category TEXT NOT NULL,
            amount REAL NOT NULL,
            occurred_at TEXT NOT NULL,
            original_text TEXT,
            package_name TEXT,
            created_at TEXT NOT NULL
        )
        """
    )
    _create_indexes(connection)


def _create_indexes(connection: sqlite3.Connection) -> None:
    connection.execute(
        """
        CREATE UNIQUE INDEX IF NOT EXISTS idx_transactions_device_id
        ON transactions (device_id, id)
        """
    )
    connection.execute(
        """
        CREATE INDEX IF NOT EXISTS idx_transactions_device_occurred_at
        ON transactions (device_id, occurred_at DESC, created_at DESC)
        """
    )
    connection.execute(
        """
        CREATE INDEX IF NOT EXISTS idx_transactions_device_category
        ON transactions (device_id, category)
        """
    )


def _migrate_transactions_table(connection: sqlite3.Connection) -> None:
    legacy_table = "transactions_legacy"
    if _table_exists(connection, legacy_table):
        connection.execute(f"DROP TABLE {legacy_table}")

    connection.execute("ALTER TABLE transactions RENAME TO transactions_legacy")
    _create_transactions_table(connection)

    legacy_rows = connection.execute(
        f"""
        SELECT *
        FROM {legacy_table}
        ORDER BY occurred_at DESC
        """
    ).fetchall()

    for row in legacy_rows:
        payload = dict(row)
        device_id = normalize_device_id(
            payload.get("device_id") or payload.get("installation_id")
        )
        transaction_id = str(
            payload.get("id") or payload.get("client_transaction_id") or ""
        ).strip()
        if not transaction_id:
            continue

        occurred_raw = payload.get("occurred_at")
        created_raw = payload.get("created_at") or occurred_raw
        if not occurred_raw or not created_raw:
            continue

        connection.execute(
            """
            INSERT OR REPLACE INTO transactions (
                row_key,
                device_id,
                id,
                source,
                payment_channel,
                merchant_name,
                category,
                amount,
                occurred_at,
                original_text,
                package_name,
                created_at
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            """,
            (
                _build_row_key(device_id, transaction_id),
                device_id,
                transaction_id,
                payload.get("source") or "device_capture",
                payload.get("payment_channel") or "未知渠道",
                payload.get("merchant_name") or "未知商户",
                payload.get("category") or "其他",
                round(float(payload.get("amount") or 0), 2),
                str(occurred_raw),
                payload.get("original_text"),
                payload.get("package_name"),
                str(created_raw),
            ),
        )

    connection.execute(f"DROP TABLE {legacy_table}")


def _get_connection() -> sqlite3.Connection:
    connection = sqlite3.connect(DB_PATH)
    connection.row_factory = sqlite3.Row
    return connection


def _row_to_record(row: sqlite3.Row) -> TransactionRecord:
    return TransactionRecord(
        id=row["id"],
        device_id=row["device_id"],
        source=row["source"],
        payment_channel=row["payment_channel"],
        merchant_name=row["merchant_name"],
        category=row["category"],
        amount=float(row["amount"]),
        occurred_at=_ensure_timezone(datetime.fromisoformat(row["occurred_at"])),
        original_text=row["original_text"],
        package_name=row["package_name"],
        created_at=_ensure_timezone(datetime.fromisoformat(row["created_at"])),
    )


def save_transaction(record: TransactionRecord) -> TransactionRecord:
    device_id = normalize_device_id(record.device_id)
    now = _ensure_timezone(record.created_at or datetime.now(CHINA_TZ))
    occurred_at = _ensure_timezone(record.occurred_at)
    row_key = _build_row_key(device_id, record.id)

    with _get_connection() as connection:
        connection.execute(
            """
            INSERT INTO transactions (
                row_key,
                device_id,
                id,
                source,
                payment_channel,
                merchant_name,
                category,
                amount,
                occurred_at,
                original_text,
                package_name,
                created_at
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(row_key) DO UPDATE SET
                source = excluded.source,
                payment_channel = excluded.payment_channel,
                merchant_name = excluded.merchant_name,
                category = excluded.category,
                amount = excluded.amount,
                occurred_at = excluded.occurred_at,
                original_text = excluded.original_text,
                package_name = excluded.package_name,
                created_at = excluded.created_at
            """,
            (
                row_key,
                device_id,
                record.id,
                record.source,
                record.payment_channel,
                record.merchant_name,
                record.category,
                round(record.amount, 2),
                occurred_at.isoformat(),
                record.original_text,
                record.package_name,
                now.isoformat(),
            ),
        )
        connection.commit()

        row = connection.execute(
            "SELECT * FROM transactions WHERE row_key = ?",
            (row_key,),
        ).fetchone()

    if row is None:
        raise RuntimeError("transaction was not saved")

    return _row_to_record(row)


def list_transactions(
    device_id: str | None,
    limit: int = 100,
    offset: int = 0,
) -> tuple[list[TransactionRecord], int]:
    normalized_device_id = normalize_device_id(device_id)
    safe_limit = min(max(limit, 1), 500)
    safe_offset = max(offset, 0)

    with _get_connection() as connection:
        total = int(
            connection.execute(
                "SELECT COUNT(*) FROM transactions WHERE device_id = ?",
                (normalized_device_id,),
            ).fetchone()[0]
        )
        rows = connection.execute(
            """
            SELECT * FROM transactions
            WHERE device_id = ?
            ORDER BY occurred_at DESC, created_at DESC
            LIMIT ? OFFSET ?
            """,
            (normalized_device_id, safe_limit, safe_offset),
        ).fetchall()

    return ([_row_to_record(row) for row in rows], total)


def get_database_status(device_id: str | None = None) -> dict[str, object]:
    db_exists = DB_PATH.exists()
    db_size_bytes = DB_PATH.stat().st_size if db_exists else 0
    normalized_device_id = normalize_device_id(device_id) if device_id is not None else None

    with _get_connection() as connection:
        total = int(connection.execute("SELECT COUNT(*) FROM transactions").fetchone()[0])
        latest_global_row = connection.execute(
            """
            SELECT * FROM transactions
            ORDER BY occurred_at DESC, created_at DESC
            LIMIT 1
            """
        ).fetchone()

        scoped_total = total
        latest_scoped_row = latest_global_row
        if normalized_device_id is not None:
            scoped_total = int(
                connection.execute(
                    "SELECT COUNT(*) FROM transactions WHERE device_id = ?",
                    (normalized_device_id,),
                ).fetchone()[0]
            )
            latest_scoped_row = connection.execute(
                """
                SELECT * FROM transactions
                WHERE device_id = ?
                ORDER BY occurred_at DESC, created_at DESC
                LIMIT 1
                """,
                (normalized_device_id,),
            ).fetchone()

    latest_transaction = None
    if latest_scoped_row is not None:
        latest_transaction = _row_to_record(latest_scoped_row)

    return {
        "db_path": str(DB_PATH),
        "db_exists": db_exists,
        "db_size_bytes": db_size_bytes,
        "transaction_count": total,
        "device_id": normalized_device_id,
        "scoped_transaction_count": scoped_total,
        "latest_transaction": latest_transaction,
    }


def build_summary(device_id: str | None) -> dict[str, object]:
    normalized_device_id = normalize_device_id(device_id)

    with _get_connection() as connection:
        rows = connection.execute(
            """
            SELECT * FROM transactions
            WHERE device_id = ?
            ORDER BY occurred_at DESC, created_at DESC
            """,
            (normalized_device_id,),
        ).fetchall()

    records = [_row_to_record(row) for row in rows]
    now = datetime.now(CHINA_TZ)
    today = now.date()
    month_anchor = today.replace(day=1)
    year_anchor = date(today.year, 1, 1)

    totals = {
        "today": 0.0,
        "month": 0.0,
        "year": 0.0,
        "lifetime": 0.0,
    }

    category_totals: defaultdict[str, float] = defaultdict(float)
    daily_totals: defaultdict[date, float] = defaultdict(float)
    monthly_totals: defaultdict[tuple[int, int], float] = defaultdict(float)
    month_cursor = date(today.year, today.month, 1)
    month_points: list[date] = []
    for _ in range(6):
        month_points.append(month_cursor)
        previous_month = month_cursor.month - 1 or 12
        previous_year = month_cursor.year - 1 if month_cursor.month == 1 else month_cursor.year
        month_cursor = date(previous_year, previous_month, 1)

    earliest_month_point = month_points[-1]

    for record in records:
        occurred_at = _ensure_timezone(record.occurred_at)
        occurred_date = occurred_at.date()

        totals["lifetime"] += record.amount
        if occurred_date == today:
            totals["today"] += record.amount
        if occurred_date >= month_anchor:
            totals["month"] += record.amount
            category_totals[record.category] += record.amount
        if occurred_date >= year_anchor:
            totals["year"] += record.amount

        if occurred_date >= today - timedelta(days=6):
            daily_totals[occurred_date] += record.amount

        if occurred_date >= earliest_month_point:
            monthly_totals[(occurred_at.year, occurred_at.month)] += record.amount

    daily_trend = []
    for index in range(6, -1, -1):
        current_day = today - timedelta(days=index)
        daily_trend.append(
            {
                "label": current_day.strftime("%m-%d"),
                "amount": round(daily_totals[current_day], 2),
            }
        )

    monthly_trend = []
    for month_point in reversed(month_points):
        monthly_trend.append(
            {
                "label": month_point.strftime("%Y-%m"),
                "amount": round(
                    monthly_totals[(month_point.year, month_point.month)],
                    2,
                ),
            }
        )

    current_month_total = max(totals["month"], 0.01)
    category_breakdown = [
        {
            "category": category,
            "amount": round(amount, 2),
            "percentage": round(amount / current_month_total, 4),
        }
        for category, amount in sorted(
            category_totals.items(),
            key=lambda item: item[1],
            reverse=True,
        )
    ]

    return {
        "totals": {key: round(value, 2) for key, value in totals.items()},
        "daily_trend": daily_trend,
        "monthly_trend": monthly_trend,
        "category_breakdown": category_breakdown,
        "recent_transactions": records[:8],
    }
