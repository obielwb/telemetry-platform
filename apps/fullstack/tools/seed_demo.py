"""Create an independently constructed, deterministic demo in a local public database.

Run after migrations: DATABASE_URL=postgresql://argus:argus@127.0.0.1:55433/argus_public
uv run --project tools python tools/seed_demo.py
The seed uses no input files, network datasets, environment files, or private exports.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import math
import os
from datetime import UTC, datetime, timedelta
from typing import Any

import psycopg
from psycopg.conninfo import conninfo_to_dict
from psycopg.types.json import Jsonb

DEMO_NOW = datetime(2026, 7, 14, 12, tzinfo=UTC)
DEMO_START = datetime(2026, 7, 1, tzinfo=UTC)
SEED_NAME = "public-synthetic-v1"
LOCAL_HOSTS = {"localhost", "127.0.0.1", "::1"}


def validate_database_url(database_url: str) -> dict[str, str]:
    """Require an explicit loopback host and the dedicated public demo database."""
    try:
        params = conninfo_to_dict(database_url)
    except psycopg.ProgrammingError as exc:
        raise ValueError(
            "DATABASE_URL must be a valid PostgreSQL connection string"
        ) from exc
    if params.get("dbname") != "argus_public":
        raise ValueError("The demo seed only accepts database argus_public")
    host = params.get("host", "")
    if host not in LOCAL_HOSTS or params.get("hostaddr", host) not in LOCAL_HOSTS:
        raise ValueError("The demo seed only accepts an explicit loopback host")
    if "service" in params or "servicefile" in params:
        raise ValueError("Connection service overrides are not allowed")
    # Pin the numeric destination so PGHOSTADDR cannot override the checked host.
    params["hostaddr"] = "::1" if host == "::1" else "127.0.0.1"
    return params


def epoch_ms(value: datetime) -> int:
    """Convert a UTC instant to integer milliseconds."""
    return int(value.timestamp() * 1000)


def build_demo() -> dict[str, list[dict[str, Any]]]:
    """Build fictional telemetry from formulas and numbered demo identities."""
    changes: list[dict[str, Any]] = []
    events: list[dict[str, Any]] = []

    def add(table: str, keys: tuple[str, ...], row: dict[str, Any]) -> None:
        """Append one source change with an explicit natural key."""
        changes.append(
            {"table": table, "pk": {key: row[key] for key in keys}, "row": row}
        )

    count = int((DEMO_NOW - DEMO_START) / timedelta(minutes=15))
    for index in range(count):
        ts = DEMO_START + timedelta(minutes=15 * index)
        stamp = epoch_ms(ts)
        cycle = 1 + 0.25 * math.sin(index * math.tau / 96)
        for region_index, entity in enumerate(("edge-demo-north", "edge-demo-south")):
            spike = entity == "edge-demo-north" and ts >= DEMO_NOW - timedelta(hours=2)
            values = {
                "requests_total": round((800 + 80 * region_index) * cycle),
                "5xx_rate_pct": round(0.15 + 0.03 * (index % 5) + (5 if spike else 0), 3),
                "latency_ms_p95": round(95 + 12 * cycle + (180 if spike else 0), 3),
            }
            for metric, value in values.items():
                shared = {
                    "source": "rpaas",
                    "entity": entity,
                    "metric": metric,
                    "value": value,
                }
                add(
                    "signal_point",
                    ("ts", "source", "entity", "metric"),
                    {"ts": stamp, **shared, "tags": '{"synthetic":true}'},
                )
                add(
                    "signal_bucket",
                    ("bts", "source", "entity", "metric"),
                    {"bts": stamp, **shared},
                )
            add(
                "rpaas_bucket",
                ("bucket_ts_ms", "region", "vhost"),
                {
                    "bucket_ts_ms": stamp,
                    "region": "demo-region",
                    "vhost": entity,
                    "requests_total": values["requests_total"],
                    "requests_4xx": 2,
                    "requests_5xx": round(
                        values["requests_total"] * values["5xx_rate_pct"] / 100
                    ),
                },
            )

    live_start = DEMO_NOW - timedelta(hours=3)
    add(
        "live_event",
        ("tid", "start_ts"),
        {
            "tid": 1,
            "start_ts": epoch_ms(live_start),
            "end_ts": epoch_ms(DEMO_NOW + timedelta(hours=1)),
            "event_key": "demo-live-001",
            "event_date": "2026-07-14",
            "slug": "demo-live",
            "channel": "demo-channel",
            "competition": "Demo Cup",
            "sport": "demo-sport",
            "team_home": "Demo North",
            "team_away": "Demo South",
            "first_seen_ts": epoch_ms(live_start - timedelta(hours=1)),
        },
    )
    deployed = DEMO_NOW - timedelta(hours=2, minutes=15)
    add(
        "tsuru_event",
        ("start_time_ms", "uniqueid"),
        {
            "start_time_ms": epoch_ms(deployed),
            "uniqueid": "demo-deploy-001",
            "kind": "deploy",
            "target_type": "app",
            "target_value": "demo-stream-service",
            "owner_type": "team",
            "owner": "demo-team",
            "end_time_ms": epoch_ms(deployed + timedelta(minutes=2)),
            "duration_ms": 120000,
            "error": None,
        },
    )
    add(
        "incident_label",
        ("id",),
        {
            "id": "demo-scenario-001",
            "ts_start": epoch_ms(DEMO_NOW - timedelta(hours=2)),
            "ts_end": epoch_ms(DEMO_NOW),
            "severity": "medium",
            "provenance": "synthetic",
            "verdict": "external",
        },
    )

    for index in range(120):
        ts = DEMO_NOW - timedelta(minutes=120 - index)
        model = "Demo TV A" if index % 2 else "Demo TV B"
        session = f"demo-session-{index:04d}"
        for event_index, event_name in enumerate(
            ("session", "screen_view", "video_view", "request")
        ):
            payload: dict[str, Any] = {
                "synthetic": True,
                "uf": "SP",
                "isp": "Demo Network",
            }
            if event_name == "request":
                payload.update(
                    {
                        "request_url": "https://stream.example.com/demo",
                        "request_status": 200,
                        "request_method": "GET",
                        "request_duration": 120 + index % 30,
                    }
                )
            elif event_name == "video_view":
                payload.update(
                    {"media_id": "demo-video", "media_title": "Synthetic live demo"}
                )
            events.append(
                {
                    "event_id": f"demo-event-{index:04d}-{event_index}",
                    "ts": (ts + timedelta(seconds=event_index)).isoformat(),
                    "event_name": event_name,
                    "session_id": session,
                    "device_id": f"demo-device-{index % 12:02d}",
                    "app_bucket": "demo",
                    "app_env": "demo",
                    "app_target": "tv",
                    "app_version": "1.0.0-demo",
                    "device_manufacturer": "Demo Devices",
                    "device_model": model,
                    "device_os": "DemoOS",
                    "route_path": "/demo/live",
                    "duration": 60,
                    "payload": payload,
                }
            )
    return {"changes": changes, "events": events}


def payload_digest(payload: dict[str, Any]) -> str:
    """Hash the complete deterministic payload for a reproducible seed marker."""
    encoded = json.dumps(payload, sort_keys=True, separators=(",", ":"), allow_nan=False)
    return hashlib.sha256(encoded.encode()).hexdigest()


def seed(database_url: str) -> dict[str, Any]:
    """Atomically seed once, merge bronze, and materialize silver and gold."""
    params = validate_database_url(database_url)
    payload = build_demo()
    digest = payload_digest(payload)
    with psycopg.connect(**params) as connection:
        with connection.cursor() as cursor:
            cursor.execute("SELECT current_database()")
            if cursor.fetchone()[0] != "argus_public":
                raise ValueError("Connected database is not argus_public")
            cursor.execute("SELECT pg_advisory_xact_lock(1128354388)")
            cursor.execute("""CREATE TABLE IF NOT EXISTS sim.public_demo_seed (
                name text PRIMARY KEY, digest text NOT NULL, seeded_at timestamptz NOT NULL DEFAULT now()
            )""")
            cursor.execute(
                "SELECT digest FROM sim.public_demo_seed WHERE name = %s", (SEED_NAME,)
            )
            previous = cursor.fetchone()
            if previous:
                if previous[0] != digest:
                    raise RuntimeError(
                        "Seed content changed; create a fresh public database to use this version"
                    )
                return {
                    "status": "already_seeded",
                    "digest": digest,
                    "sim_now": DEMO_NOW.isoformat(),
                }
            cursor.execute("SELECT sim.set_clock(%s, 0)", (DEMO_NOW,))
            cursor.execute("SELECT COALESCE(max(lsn), 0) FROM bronze.change_log")
            first_lsn = cursor.fetchone()[0] + 1
            with cursor.copy("""COPY bronze.change_log
                (source_table, op, pk, after, captured_at) FROM STDIN""") as copy:
                for change in payload["changes"]:
                    copy.write_row(
                        (
                            change["table"],
                            "i",
                            Jsonb(change["pk"]),
                            Jsonb(change["row"]),
                            DEMO_NOW,
                        )
                    )
            cursor.execute("SELECT max(lsn) FROM bronze.change_log")
            last_lsn = cursor.fetchone()[0]
            cursor.execute(
                "SELECT * FROM bronze.merge_todas(%s, %s)", (first_lsn, last_lsn)
            )
            columns = tuple(payload["events"][0])
            # Reserve identifiers through the shared sequence, as the worker does.
            cursor.execute(
                "SELECT nextval('bronze.change_log_lsn_seq') FROM generate_series(1, %s)",
                (len(payload["events"]),),
            )
            event_lsns = [row[0] for row in cursor.fetchall()]
            with cursor.copy(
                "COPY bronze.event ("
                + ", ".join(columns)
                + ", _lsn, _captured_at) FROM STDIN"
            ) as copy:
                for event_lsn, event in zip(event_lsns, payload["events"], strict=True):
                    values = [
                        Jsonb(event[key]) if key == "payload" else event[key]
                        for key in columns
                    ]
                    copy.write_row((*values, event_lsn, DEMO_NOW))
            # One large bounded batch covers this deliberately small demo dataset.
            cursor.execute(
                "SELECT * FROM etl.executar_bronze_silver(%s)",
                (len(payload["changes"]) + len(payload["events"]) + 1,),
            )
            result = cursor.fetchone()
            if result[0] == "falha":
                raise RuntimeError(f"Bronze to silver failed: {result[-1]}")
            cursor.execute(
                "SELECT * FROM etl.executar_silver_gold(%s)", (60 * 60 * 24 * 32,)
            )
            result = cursor.fetchone()
            if result[0] == "falha":
                raise RuntimeError(f"Silver to gold failed: {result[-1]}")
            cursor.execute("SELECT gold.build_deploy_event()")
            cursor.execute(
                "INSERT INTO sim.public_demo_seed (name, digest) VALUES (%s, %s)",
                (SEED_NAME, digest),
            )
    return {
        "status": "seeded",
        "changes": len(payload["changes"]),
        "events": len(payload["events"]),
        "digest": digest,
        "sim_now": DEMO_NOW.isoformat(),
    }


def main() -> None:
    """Read an explicit destination and report the seed result as JSON."""
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--database-url", default=os.environ.get("DATABASE_URL"))
    args = parser.parse_args()
    if not args.database_url:
        parser.error(
            "Set DATABASE_URL or pass --database-url for the local argus_public database"
        )
    try:
        result = seed(args.database_url)
    except (ValueError, RuntimeError) as exc:
        parser.exit(1, f"Seed refused: {exc}\n")
    print(json.dumps(result, sort_keys=True))


if __name__ == "__main__":
    main()
