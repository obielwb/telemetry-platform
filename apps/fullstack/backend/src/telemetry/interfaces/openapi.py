"""OpenAPI 3.1 specification for the query API.

Accepted filter and dimension values come from the same constants used by
request validation. Building the document in Python also avoids packaging a
separate YAML file and parser. Server URLs are derived from each request.
"""

from typing import Any

from flask import request

from telemetry.application.signals import LIMITE_MAXIMO, LIMITE_PADRAO
from telemetry.application.timeline import LIMITE_POR_RAIA
from telemetry.infrastructure.postgres import (
    COLUNAS_AGRUPAVEIS,
    COLUNAS_FILTRAVEIS,
)

# PostgreSQL applies all filters in the same WHERE clause; the planner chooses
# the access path.
BREAKDOWN_FIELDS = COLUNAS_AGRUPAVEIS
FACET_FIELDS = COLUNAS_AGRUPAVEIS
POST_FILTERS = sorted(COLUNAS_FILTRAVEIS - {"session_id", "device_id", "event_name"})

API_VERSION = "1.0.0"

# Filters shared by /events and metric endpoints.
_FILTER_PARAMS = [
    ("session_id", "Filter by session identifier."),
    ("device_id", "Filter by device identifier."),
    ("event_name", "Filter by event type."),
    *[(name, f"Filter by {name}; combines with other filters.") for name in POST_FILTERS],
]


def _parameter(name: str, description: str, **schema: Any) -> dict[str, Any]:
    """Build an OpenAPI query parameter.

    Args:
        name (str): Parameter name.
        description (str): Parameter description.
        **schema (Any): Additional schema attributes.

    Returns:
        dict[str, Any]: OpenAPI parameter definition.
    """
    return {
        "name": name,
        "in": "query",
        "required": False,
        "description": description,
        "schema": {"type": "string", **schema},
    }


def _hypothesis_paths() -> dict[str, Any]:
    """Build the hypothesis endpoint definitions.

    Returns:
        dict[str, Any]: Path and operation definitions.
    """
    hypothesis_id = {
        "name": "hypothesis_id",
        "in": "path",
        "required": True,
        "schema": {"type": "integer", "minimum": 1},
    }
    return {
        "/api/v1/hypothesis-runs": {
            "get": {
                "tags": ["Hypotheses"],
                "summary": "List completed analysis runs",
                "parameters": [
                    {
                        "name": "limit",
                        "in": "query",
                        "schema": {"type": "integer", "default": 50, "maximum": 200},
                    },
                    {"name": "before_run_id", "in": "query", "schema": {"type": "integer"}},
                ],
                "responses": {"200": {"description": "Completed runs"}},
            }
        },
        "/api/v1/hypotheses": {
            "get": {
                "tags": ["Hypotheses"],
                "summary": "List generated hypotheses",
                "parameters": [
                    {"name": name, "in": "query", "schema": {"type": "string"}}
                    for name in (
                        "family",
                        "kind",
                        "confidence",
                        "review_status",
                        "source",
                        "entity",
                        "from",
                        "to",
                        "cursor",
                    )
                ]
                + [
                    {"name": "run_id", "in": "query", "schema": {"type": "integer"}},
                    {
                        "name": "limit",
                        "in": "query",
                        "schema": {"type": "integer", "default": 50, "maximum": 200},
                    },
                ],
                "responses": {"200": {"description": "Keyset-paginated hypotheses"}},
            }
        },
        "/api/v1/hypotheses/{hypothesis_id}": {
            "get": {
                "tags": ["Hypotheses"],
                "summary": "Get hypothesis details",
                "parameters": [hypothesis_id],
                "responses": {
                    "200": {"description": "Features, evidence, and feedback"},
                    "404": {"$ref": "#/components/responses/NaoEncontrado"},
                },
            }
        },
        "/api/v1/hypotheses/{hypothesis_id}/feedback": {
            "post": {
                "tags": ["Hypotheses"],
                "summary": "Record hypothesis feedback",
                "description": "`reviewer_ref` is self-reported and is not verified.",
                "parameters": [hypothesis_id],
                "requestBody": {
                    "required": True,
                    "content": {
                        "application/json": {
                            "schema": {
                                "type": "object",
                                "required": ["verdict", "idempotency_key"],
                                "properties": {
                                    "verdict": {
                                        "enum": ["confirmed", "partially_confirmed", "rejected"]
                                    },
                                    "note": {"type": "string", "maxLength": 2000},
                                    "reviewer_ref": {"type": "string", "maxLength": 128},
                                    "idempotency_key": {"type": "string", "format": "uuid"},
                                },
                            }
                        }
                    },
                },
                "responses": {
                    "200": {"description": "Idempotent replay"},
                    "201": {"description": "Feedback created"},
                    "404": {"$ref": "#/components/responses/NaoEncontrado"},
                    "409": {"description": "Idempotency key already used with a different payload"},
                    "422": {"$ref": "#/components/responses/Invalido"},
                },
            }
        },
        "/api/v1/hypotheses/{hypothesis_id}/refinement": {
            "post": {
                "tags": ["Hypotheses"],
                "summary": "Refine a hypothesis with Ollama",
                "description": (
                    "Uses the generated hypothesis and returns source citations for its "
                    "claims. Does not modify the diagnosis."
                ),
                "parameters": [hypothesis_id],
                "requestBody": {
                    "required": True,
                    "content": {
                        "application/json": {
                            "schema": {
                                "type": "object",
                                "additionalProperties": False,
                                "properties": {"question": {"type": "string", "maxLength": 500}},
                            }
                        }
                    },
                },
                "responses": {
                    "200": {"description": "Refined response with traceable citations"},
                    "404": {"$ref": "#/components/responses/NaoEncontrado"},
                    "422": {"$ref": "#/components/responses/Invalido"},
                    "503": {
                        "description": "Ollama unavailable or response unsupported by evidence"
                    },
                },
            }
        },
    }


def _common_query_parameters() -> list[dict[str, Any]]:
    """Build reusable query parameters.

    Returns:
        list[dict[str, Any]]: OpenAPI parameter definitions.
    """
    params = [_parameter(name, description) for name, description in _FILTER_PARAMS]
    params += [
        _parameter(
            "from",
            "Period start in ISO 8601 format. Omitted periods use the default window.",
            format="date-time",
        ),
        _parameter("to", "Period end in ISO 8601 format.", format="date-time"),
    ]
    return params


def _pagination_parameters() -> list[dict[str, Any]]:
    """Build limit and cursor parameters.

    Returns:
        list[dict[str, Any]]: Pagination parameter definitions.
    """
    return [
        {
            "name": "limit",
            "in": "query",
            "required": False,
            "description": "Number of events per page.",
            "schema": {"type": "integer", "minimum": 1, "maximum": 500, "default": 50},
        },
        _parameter(
            "cursor",
            "Opaque pagination cursor. A null `next_cursor` marks the final page.",
        ),
    ]


def _event_schema() -> dict[str, Any]:
    """Build the telemetry event schema.

    Returns:
        dict[str, Any]: Event schema.
    """
    return {
        "type": "object",
        "description": (
            "Telemetry event. Event-specific fields such as error_*, media_*, "
            "capabilities_*, and request_* appear in `attributes`."
        ),
        "properties": {
            "event_id": {
                "type": "string",
                "description": (
                    "Event identifier supplied by the sender or derived deterministically "
                    "from content for idempotent ingestion."
                ),
                "example": ("3b5d31ce4020a1f8d4c9e2b7a6f0123456789abcdef123456789abcdef1234"),
            },
            "event_name": {
                "type": "string",
                "description": (
                    "Event type. Known types are request, screen_view, session, video_view, "
                    "vitals, and error; other types use the generic event path."
                ),
                "example": "error",
            },
            "occurred_at": {
                "type": "string",
                "format": "date-time",
                "description": "Event time on the device, in UTC.",
            },
            "ingested_at": {
                "type": ["string", "null"],
                "format": "date-time",
                "description": (
                    "Worker ingestion time. Its difference from `occurred_at` is ingestion "
                    "delay; historical replay can produce a large delay."
                ),
            },
            "session_id": {"type": "string"},
            "device_id": {"type": "string"},
            "user_id_hash": {
                "type": ["string", "null"],
                "description": (
                    "Salted user identifier hash for grouping events without returning the "
                    "original identifier."
                ),
            },
            "duration_ms": {
                "type": ["number", "null"],
                "description": (
                    "Duration in milliseconds, converted from seconds stored in the database."
                ),
            },
            "action": {"type": ["string", "null"], "example": "open"},
            "route_path": {"type": ["string", "null"], "example": "vod"},
            "app_bucket": {"type": ["string", "null"]},
            "app_env": {"type": ["string", "null"]},
            "app_target": {"type": ["string", "null"], "example": "dom-philco-netrange-2021"},
            "app_version": {"type": ["string", "null"]},
            "app_resolution": {"type": ["string", "null"]},
            "device_manufacturer": {"type": ["string", "null"], "example": "Philco"},
            "device_model": {"type": ["string", "null"]},
            "device_model_year": {
                "oneOf": [{"type": "integer"}, {"type": "string"}, {"type": "null"}],
                "description": ("Device model year. Text values such as 'unknown' are accepted."),
            },
            "device_os": {"type": ["string", "null"], "example": "NetRange"},
            "device_os_version": {"type": ["string", "null"]},
            "device_resolution": {"type": ["string", "null"]},
            "clock_skew": {
                "type": "boolean",
                "description": (
                    "Flags a device timestamp outside the expected range. The event is retained."
                ),
            },
            "attributes": {
                "type": "object",
                "additionalProperties": True,
                "description": ("Event-specific fields after the API's configured redaction."),
            },
        },
        "required": ["event_id", "event_name", "occurred_at", "session_id", "device_id"],
    }


def _next_cursor_schema() -> dict[str, Any]:
    """Build the pagination cursor schema.

    Returns:
        dict[str, Any]: Cursor schema.
    """
    return {
        "type": ["string", "null"],
        "description": ("Opaque cursor for the next page. Null means there are no more results."),
    }


def _query_stats_schema() -> dict[str, Any]:
    """Build the query statistics schema.

    Returns:
        dict[str, Any]: Query statistics schema.
    """
    return {
        "type": "object",
        "description": (
            "Query execution statistics. Legacy strategy labels are retained for compatibility."
        ),
        "properties": {
            "strategy": {
                "type": "string",
                "enum": ["table:session", "gsi2:device", "gsi1:fanout", "table:scan"],
                "description": (
                    "Access strategy label. Legacy labels are retained for compatibility."
                ),
            },
            "queries": {"type": "integer", "description": "Number of database queries."},
            "scanned": {"type": "integer", "description": "Number of rows scanned."},
            "returned": {
                "type": "integer",
                "description": "Number of items returned after filtering.",
            },
        },
    }


def build_spec() -> dict[str, Any]:
    """Build the OpenAPI 3.1 document.

    Returns:
        dict[str, Any]: Complete OpenAPI specification.
    """
    event_schema = _event_schema()
    common = _common_query_parameters()

    spec = {
        "openapi": "3.1.0",
        "info": {
            "title": "Telemetry Platform — Query API",
            "version": API_VERSION,
            "description": (
                "Telemetry and hypothesis queries for the dashboard. Event ingestion uses "
                "a separate path; hypothesis feedback is the persistent write exposed "
                "here. Optional refinement does not modify the generated diagnosis.\n\n"
                "### Query scope\n\n"
                "Queries accept cumulative filters and time windows. Use bounded windows "
                "and appropriate identifiers to limit database work.\n\n"
                "### Privacy\n\n"
                "`user_id` is returned as a salted hash, and authorization headers are "
                "redacted. Raw data remains in PostgreSQL and requires separate access "
                "controls.\n\n"
                "### Local demo\n\n"
                "The supported loopback demo disables authentication. Security "
                "requirements below describe the authenticated API contract."
            ),
        },
        # Derive the server URL from the current request.
        "servers": [{"url": _server_url(), "description": "Current request host"}],
        "tags": [
            {"name": "Events", "description": "Event search and details"},
            {"name": "Investigation", "description": "Sessions and devices"},
            {"name": "Metrics", "description": "Chart aggregations"},
            {
                "name": "Gold",
                "description": ("Series, context windows, and virtual time, bounded by sim.now()."),
            },
            {"name": "Health", "description": "Availability probes"},
        ],
        "paths": {
            "/api/v1/events": {
                "get": {
                    "tags": ["Events"],
                    "summary": "Search events with cumulative filters",
                    "description": ("Filters combine. Results are ordered newest first."),
                    "parameters": common + _pagination_parameters(),
                    "responses": {
                        "200": {
                            "description": "Event page",
                            "content": {
                                "application/json": {
                                    "schema": {
                                        "type": "object",
                                        "properties": {
                                            "items": {"type": "array", "items": event_schema},
                                            "next_cursor": _next_cursor_schema(),
                                            "query": _query_stats_schema(),
                                        },
                                    }
                                }
                            },
                        },
                        "422": {"$ref": "#/components/responses/Invalido"},
                    },
                }
            },
            "/api/v1/sessions/{session_id}": {
                "get": {
                    "tags": ["Investigation"],
                    "summary": "Get a session timeline",
                    "description": (
                        "Returns session events in chronological order for investigation."
                    ),
                    "parameters": [
                        {
                            "name": "session_id",
                            "in": "path",
                            "required": True,
                            "schema": {"type": "string"},
                        },
                        {
                            "name": "limit",
                            "in": "query",
                            "required": False,
                            "schema": {
                                "type": "integer",
                                "minimum": 1,
                                "maximum": 1000,
                                "default": 200,
                            },
                        },
                    ],
                    "responses": {
                        "200": {
                            "description": "Session events and summary",
                            "content": {
                                "application/json": {
                                    "schema": {
                                        "type": "object",
                                        "properties": {
                                            "session_id": {"type": "string"},
                                            "events": {"type": "array", "items": event_schema},
                                            "summary": {
                                                "type": "object",
                                                "description": "Investigation summary.",
                                                "properties": {
                                                    "event_count": {"type": "integer"},
                                                    "error_count": {"type": "integer"},
                                                    "by_event_name": {"type": "object"},
                                                    "started_at": {"type": "string"},
                                                    "ended_at": {"type": "string"},
                                                    "duration_seconds": {"type": "number"},
                                                    "device": {"type": "object"},
                                                    "app": {"type": "object"},
                                                },
                                            },
                                            "next_cursor": _next_cursor_schema(),
                                            "query": _query_stats_schema(),
                                        },
                                    }
                                }
                            },
                        },
                        "404": {"$ref": "#/components/responses/NaoEncontrado"},
                    },
                }
            },
            "/api/v1/sessions/{session_id}/events/{event_id}": {
                "get": {
                    "tags": ["Investigation"],
                    "summary": "Get an event",
                    "description": ("The session identifier scopes the event lookup."),
                    "parameters": [
                        {
                            "name": "session_id",
                            "in": "path",
                            "required": True,
                            "schema": {"type": "string"},
                        },
                        {
                            "name": "event_id",
                            "in": "path",
                            "required": True,
                            "schema": {"type": "string"},
                        },
                    ],
                    "responses": {
                        "200": {
                            "description": "Event",
                            "content": {"application/json": {"schema": event_schema}},
                        },
                        "404": {"$ref": "#/components/responses/NaoEncontrado"},
                    },
                }
            },
            "/api/v1/devices/{device_id}": {
                "get": {
                    "tags": ["Investigation"],
                    "summary": "Get device event history",
                    "parameters": [
                        {
                            "name": "device_id",
                            "in": "path",
                            "required": True,
                            "schema": {"type": "string"},
                        }
                    ]
                    + common
                    + _pagination_parameters(),
                    "responses": {
                        "200": {
                            "description": "Device events",
                            "content": {
                                "application/json": {
                                    "schema": {
                                        "type": "object",
                                        "properties": {
                                            "items": {"type": "array", "items": event_schema},
                                            "next_cursor": _next_cursor_schema(),
                                            "query": _query_stats_schema(),
                                        },
                                    }
                                }
                            },
                        }
                    },
                }
            },
            "/api/v1/metrics/breakdown": {
                "get": {
                    "tags": ["Metrics"],
                    "summary": "Group and count by one dimension",
                    "parameters": common
                    + [
                        {
                            "name": "dimension",
                            "in": "query",
                            "required": True,
                            "description": "Grouping field.",
                            "schema": {"type": "string", "enum": sorted(BREAKDOWN_FIELDS)},
                        },
                        {
                            "name": "limit",
                            "in": "query",
                            "required": False,
                            "description": "Maximum groups, ordered largest first.",
                            "schema": {
                                "type": "integer",
                                "minimum": 1,
                                "maximum": 100,
                                "default": 20,
                            },
                        },
                    ],
                    "responses": {
                        "200": {
                            "description": "Groups ordered by count",
                            "content": {
                                "application/json": {
                                    "schema": {
                                        "type": "object",
                                        "properties": {
                                            "dimension": {"type": "string"},
                                            "total": {"type": "integer"},
                                            "groups": {
                                                "type": "array",
                                                "items": {
                                                    "type": "object",
                                                    "properties": {
                                                        "key": {"type": "string"},
                                                        "count": {"type": "integer"},
                                                        "share": {
                                                            "type": "number",
                                                            "description": (
                                                                "Fraction of the total, rounded "
                                                                "to four decimal places."
                                                            ),
                                                        },
                                                        "average_duration_ms": {
                                                            "type": ["number", "null"]
                                                        },
                                                    },
                                                },
                                            },
                                        },
                                    }
                                }
                            },
                        },
                        "422": {"$ref": "#/components/responses/Invalido"},
                    },
                }
            },
            "/api/v1/metrics/crosstab": {
                "get": {
                    "tags": ["Metrics"],
                    "summary": "Cross-tabulate two dimensions",
                    "description": ("Returns counts for pairs of dimension values for a heatmap."),
                    "parameters": common
                    + [
                        {
                            "name": "dimension_x",
                            "in": "query",
                            "required": True,
                            "description": "First-axis field.",
                            "schema": {"type": "string", "enum": sorted(BREAKDOWN_FIELDS)},
                        },
                        {
                            "name": "dimension_y",
                            "in": "query",
                            "required": True,
                            "description": "Second-axis field.",
                            "schema": {"type": "string", "enum": sorted(BREAKDOWN_FIELDS)},
                        },
                        {
                            "name": "limit",
                            "in": "query",
                            "required": False,
                            "description": "Maximum cells, ordered largest first.",
                            "schema": {
                                "type": "integer",
                                "minimum": 1,
                                "maximum": 200,
                                "default": 50,
                            },
                        },
                    ],
                    "responses": {
                        "200": {"description": "Cross-tabulation cells"},
                        "422": {"$ref": "#/components/responses/Invalido"},
                    },
                }
            },
            "/api/v1/metrics/timeseries": {
                "get": {
                    "tags": ["Metrics"],
                    "summary": "Get event volume over time",
                    "description": (
                        "With `compare=true`, also returns the immediately preceding window of "
                        "equal duration and the change between windows. Requires `from` and `to`."
                    ),
                    "parameters": common
                    + [
                        {
                            "name": "interval",
                            "in": "query",
                            "required": False,
                            "description": "Bucket size in minutes.",
                            "schema": {
                                "type": "integer",
                                "minimum": 1,
                                "maximum": 1440,
                                "default": 60,
                            },
                        },
                        {
                            "name": "compare",
                            "in": "query",
                            "required": False,
                            "description": "Compare with the previous window of equal duration.",
                            "schema": {"type": "boolean", "default": False},
                        },
                    ],
                    "responses": {
                        "200": {
                            "description": "Buckets and optional comparison",
                            "content": {
                                "application/json": {
                                    "schema": {
                                        "type": "object",
                                        "properties": {
                                            "interval_minutes": {"type": "integer"},
                                            "total": {"type": "integer"},
                                            "buckets": {
                                                "type": "array",
                                                "items": {
                                                    "type": "object",
                                                    "properties": {
                                                        "bucket": {
                                                            "type": "string",
                                                            "format": "date-time",
                                                        },
                                                        "count": {"type": "integer"},
                                                        "by_event_name": {"type": "object"},
                                                    },
                                                },
                                            },
                                            "previous": {
                                                "type": "object",
                                                "description": "Present only when compare=true.",
                                            },
                                            "change": {
                                                "type": "object",
                                                "description": "Absolute and proportional change.",
                                                "properties": {
                                                    "absolute": {"type": "integer"},
                                                    "ratio": {"type": ["number", "null"]},
                                                },
                                            },
                                        },
                                    }
                                }
                            },
                        },
                        "422": {"$ref": "#/components/responses/Invalido"},
                    },
                }
            },
            "/api/v1/facets": {
                "get": {
                    "tags": ["Metrics"],
                    "summary": "List available filter values",
                    "description": (
                        "Supplies dashboard filter suggestions. Personal-data fields are not "
                        "accepted."
                    ),
                    "parameters": [
                        {
                            "name": "field",
                            "in": "query",
                            "required": False,
                            "description": "Repeatable. Omit to use the default field set.",
                            "schema": {
                                "type": "array",
                                "items": {"type": "string", "enum": sorted(FACET_FIELDS)},
                            },
                            "style": "form",
                            "explode": True,
                        },
                        {
                            "name": "limit",
                            "in": "query",
                            "required": False,
                            "schema": {
                                "type": "integer",
                                "minimum": 1,
                                "maximum": 100,
                                "default": 20,
                            },
                        },
                    ],
                    "responses": {
                        "200": {
                            "description": "Values by field",
                            "content": {
                                "application/json": {
                                    "schema": {
                                        "type": "object",
                                        "properties": {
                                            "facets": {
                                                "type": "object",
                                                "additionalProperties": {
                                                    "type": "array",
                                                    "items": {"type": "string"},
                                                },
                                            }
                                        },
                                    }
                                }
                            },
                        },
                        "422": {"$ref": "#/components/responses/Invalido"},
                    },
                }
            },
            "/api/v1/clock": {
                "get": {
                    "tags": ["Gold"],
                    "summary": "Get the virtual current time",
                    "description": (
                        "All dashboard windows use this investigation clock, which can differ "
                        "from the browser's wall clock."
                    ),
                    "responses": {
                        "200": {
                            "description": "Virtual clock",
                            "content": {
                                "application/json": {
                                    "schema": {
                                        "type": "object",
                                        "properties": {
                                            "sim_now": {"type": "string", "format": "date-time"},
                                            "speed": {"type": "number"},
                                            "updated_at": {
                                                "type": "string",
                                                "format": "date-time",
                                            },
                                        },
                                    }
                                }
                            },
                        }
                    },
                }
            },
            "/api/v1/series": {
                "get": {
                    "tags": ["Gold"],
                    "summary": "Get telemetry in 15-minute buckets",
                    "description": (
                        "Reads `gold.v_feature_bucket`. The database view enforces virtual-time "
                        "visibility through `available_at`."
                    ),
                    "parameters": [
                        _parameter("source", "Source identifier."),
                        _parameter("entity", "Entity within the source."),
                        _parameter("metric", "Metric."),
                        _parameter("from", "Window start in ISO 8601 format."),
                        _parameter("to", "Window end in ISO 8601 format."),
                        {
                            "name": "window_hours",
                            "in": "query",
                            "required": False,
                            "description": (
                                "Default lookback window from sim.now() when from/to are omitted."
                            ),
                            "schema": {
                                "type": "integer",
                                "minimum": 1,
                                "maximum": 8760,
                                "default": 24,
                            },
                        },
                        {
                            "name": "limit",
                            "in": "query",
                            "required": False,
                            "schema": {
                                "type": "integer",
                                "minimum": 1,
                                "maximum": 20000,
                                "default": 5000,
                            },
                        },
                    ],
                    "responses": {
                        "200": {"description": "Series points"},
                        "422": {"$ref": "#/components/responses/Invalido"},
                    },
                }
            },
            "/api/v1/sources": {
                "get": {
                    "tags": ["Gold"],
                    "summary": "List sources and their freshness",
                    "description": (
                        "`ultimo_bucket` records the latest visible bucket for each source, "
                        "allowing delayed reporting to be distinguished from operational changes."
                    ),
                    "responses": {"200": {"description": "Sources"}},
                }
            },
            "/api/v1/incidents": {
                "get": {
                    "tags": ["Gold"],
                    "summary": "Get reference incident windows",
                    "description": (
                        "Excludes `detector-derived` labels by default because evaluating against "
                        "detector-generated labels measures agreement rather than independent "
                        "accuracy. Set `include_derived=true` to include them."
                    ),
                    "parameters": [
                        {
                            "name": "origem",
                            "in": "query",
                            "required": False,
                            "schema": {
                                "type": "string",
                                "enum": ["incidents", "incident_label", "detector"],
                            },
                        },
                        {
                            "name": "include_derived",
                            "in": "query",
                            "required": False,
                            "description": "Include labels derived from the detector itself.",
                            "schema": {"type": "boolean", "default": False},
                        },
                        {
                            "name": "limit",
                            "in": "query",
                            "required": False,
                            "schema": {
                                "type": "integer",
                                "minimum": 1,
                                "maximum": 1000,
                                "default": 100,
                            },
                        },
                    ],
                    "responses": {
                        "200": {"description": "Incident windows"},
                        "422": {"$ref": "#/components/responses/Invalido"},
                    },
                }
            },
            "/api/v1/live-events": {
                "get": {
                    "tags": ["Gold"],
                    "summary": "Get the live broadcast calendar",
                    "description": (
                        "Groups simultaneous feeds by `event_key`, rather than time alone. The "
                        "`feeds` field lists the feeds associated with each event."
                    ),
                    "parameters": [
                        {
                            "name": "limit",
                            "in": "query",
                            "required": False,
                            "schema": {
                                "type": "integer",
                                "minimum": 1,
                                "maximum": 500,
                                "default": 50,
                            },
                        }
                    ],
                    "responses": {"200": {"description": "Broadcasts"}},
                }
            },
            "/api/v1/changes": {
                "get": {
                    "tags": ["Gold"],
                    "summary": "Get deployment changes in a window",
                    "description": (
                        "Returns discrete deployment events from the supported deployment source. "
                        "Other operational changes may exist only as metric series."
                    ),
                    "parameters": [
                        _parameter(
                            "from", "Window start, compared with started_at.", format="date-time"
                        ),
                        _parameter("to", "Window end.", format="date-time"),
                        {
                            "name": "limit",
                            "in": "query",
                            "required": False,
                            "schema": {
                                "type": "integer",
                                "minimum": 1,
                                "maximum": 2000,
                                "default": 200,
                            },
                        },
                    ],
                    "responses": {
                        "200": {"description": "Deployment events"},
                        "422": {"$ref": "#/components/responses/Invalido"},
                    },
                }
            },
            "/api/v1/references/stable-window": {
                "get": {
                    "tags": ["Gold"],
                    "summary": "Find an incident-free reference window",
                    "description": (
                        "Searches backward in duration_minutes increments for a window without "
                        "overlap in gold.v_incident_window, stopping after 200 attempts."
                    ),
                    "parameters": [
                        {
                            "name": "duration_minutes",
                            "in": "query",
                            "required": False,
                            "schema": {
                                "type": "integer",
                                "minimum": 1,
                                "maximum": 1440,
                                "default": 60,
                            },
                        },
                        _parameter(
                            "before",
                            "Latest permitted window end. Defaults to sim.now().",
                            format="date-time",
                        ),
                    ],
                    "responses": {"200": {"description": "Matching window, or found=false"}},
                }
            },
            "/api/v1/references/last-live-peak": {
                "get": {
                    "tags": ["Gold"],
                    "summary": "Find the most recent live event before a time",
                    "parameters": [
                        _parameter(
                            "before",
                            "Latest permitted event start. Defaults to sim.now().",
                            format="date-time",
                        ),
                    ],
                    "responses": {"200": {"description": "Matching event, or found=false"}},
                }
            },
            "/api/v1/timeline": {
                "get": {
                    "tags": ["Gold"],
                    "summary": "Get six source lanes for the timeline",
                    "description": (
                        "Four series lanes, one deployment lane, and one incident lane. "
                        "Defaults to the three hours before sim.now(). Each lane returns "
                        f"at most {LIMITE_POR_RAIA} entries. Series are uniformly sampled "
                        "across the full window. Discrete events are truncated in "
                        "chronological order, with truncation reported in the response."
                    ),
                    "parameters": [
                        _parameter("from", "Window start in ISO 8601 format.", format="date-time"),
                        _parameter("to", "Window end in ISO 8601 format.", format="date-time"),
                        _parameter(
                            "window_minutes",
                            "Lookback in minutes before 'to' when 'from' is omitted.",
                            type="integer",
                            minimum=5,
                            maximum=10080,
                        ),
                    ],
                    "responses": {
                        "200": {
                            "description": (
                                "Lanes with `count` and `truncated`. Top-level `truncated` is "
                                "true if any "
                                "lane was reduced."
                            )
                        },
                        "422": {"$ref": "#/components/responses/Invalido"},
                    },
                }
            },
            "/api/v1/anomalies": {
                "get": {
                    "tags": ["Gold"],
                    "summary": "Get anomalies from a detector run",
                    "description": (
                        "Returns anomalies for the requested run, or the latest run when omitted. "
                        "No generated findings means an empty result."
                    ),
                    "parameters": [
                        {
                            "name": "run_id",
                            "in": "query",
                            "required": False,
                            "description": "Run identifier. Defaults to the latest run.",
                            "schema": {"type": "integer"},
                        },
                        {
                            "name": "limit",
                            "in": "query",
                            "required": False,
                            "schema": {
                                "type": "integer",
                                "minimum": 1,
                                "maximum": 2000,
                                "default": 200,
                            },
                        },
                    ],
                    "responses": {"200": {"description": "Anomalies"}},
                }
            },
            "/api/v1/signals": {
                "get": {
                    "tags": ["Sinais"],
                    "summary": "Get signals with active deviations",
                    "description": (
                        "Includes groups whose latest bucket remains outside the hourly baseline. "
                        "This query is separate from hypothesis generation.\n\n"
                        "Supports the same dimension filters as the exploration, comparison, and "
                        "time-cut views. Filters also constrain the baseline so comparisons use "
                        "the same scope."
                    ),
                    "parameters": [
                        _parameter(
                            "from",
                            "Window start in ISO 8601 format. Defaults to six hours before 'to'.",
                            format="date-time",
                        ),
                        _parameter(
                            "to",
                            "Window end in ISO 8601 format. Defaults to sim.now().",
                            format="date-time",
                        ),
                        _parameter("source", "Filter by source."),
                        _parameter("entity", "Filter by entity."),
                        _parameter("metric", "Filter by metric."),
                        _parameter(
                            "tem_jogo",
                            "Filter by live-broadcast window (`true`/`false`).",
                        ),
                        _parameter(
                            "limit",
                            (
                                f"Maximum signals, ordered by deviation. Default "
                                f"{LIMITE_PADRAO}, maximum {LIMITE_MAXIMO}."
                            ),
                            type="integer",
                            minimum=1,
                            maximum=LIMITE_MAXIMO,
                            default=LIMITE_PADRAO,
                        ),
                    ],
                    "responses": {
                        "200": {
                            "description": (
                                "Active signals. `count` is the size of `items`; `truncated` "
                                "indicates "
                                "additional qualifying signals beyond `limit`."
                            )
                        },
                        "422": {"$ref": "#/components/responses/Invalido"},
                    },
                }
            },
            "/api/v1/series/facets": {
                "get": {
                    "tags": ["Series"],
                    "summary": "List distinct series dimensions",
                    "description": (
                        "Supplies scope filters and groupings from aggregate series rather than "
                        "session-level events."
                    ),
                    "parameters": [
                        _parameter(
                            "field",
                            (
                                "Dimension in `gold.v_feature_bucket`: source, entity, metric, "
                                "hora_brt, "
                                "dow, or tem_jogo. Repeatable."
                            ),
                        ),
                        _parameter(
                            "limit", "Maximum values per dimension (1–500).", type="integer"
                        ),
                    ],
                    "responses": {
                        "200": {"description": "Values by dimension"},
                        "422": {"$ref": "#/components/responses/Invalido"},
                    },
                }
            },
            "/api/v1/series/breakdown": {
                "get": {
                    "tags": ["Series"],
                    "summary": "Group a series by one dimension",
                    "description": (
                        "Count metrics use SUM; rate metrics use AVG. Select a window with "
                        "'from'/'to' or 'window_hours'; the default is the last 24 hours up to "
                        "sim.now(). Dimensions can also be used as scope filters."
                    ),
                    "parameters": [
                        _parameter(
                            "dimension",
                            (
                                "Required dimension in `gold.v_feature_bucket`: source, entity, "
                                "metric, "
                                "hora_brt, dow, or tem_jogo."
                            ),
                        ),
                        _parameter(
                            "metric", "Metric to aggregate, such as sessions or error_rate_pct."
                        ),
                        _parameter("from", "Window start in ISO 8601 format.", format="date-time"),
                        _parameter("to", "Window end in ISO 8601 format.", format="date-time"),
                        _parameter(
                            "window_hours", "Window in hours ending at sim.now().", type="integer"
                        ),
                        _parameter(
                            "window_minutes",
                            "Window in minutes ending at sim.now(), including sub-hour periods.",
                            type="integer",
                        ),
                        _parameter("limit", "Maximum number of groups (1–1000).", type="integer"),
                    ],
                    "responses": {
                        "200": {"description": "Groups with values and shares"},
                        "422": {"$ref": "#/components/responses/Invalido"},
                    },
                }
            },
            "/api/v1/series/timeseries": {
                "get": {
                    "tags": ["Series"],
                    "summary": "Get an aggregated time series by metric",
                    "description": (
                        "Each bucket includes `by_metric` for plotting volume and errors "
                        "together. `date_bin` aligns buckets to a fixed origin across windows. "
                        "Select 'from'/'to' or 'window_hours'; the default is the last 24 hours "
                        "up to sim.now(). Dimensions can also be scope filters."
                    ),
                    "parameters": [
                        _parameter(
                            "metric", "Metric to aggregate. When omitted, sums count metrics."
                        ),
                        _parameter("interval", "Minutes per bucket (5–1440).", type="integer"),
                        _parameter("from", "Window start in ISO 8601 format.", format="date-time"),
                        _parameter("to", "Window end in ISO 8601 format.", format="date-time"),
                        _parameter(
                            "window_hours", "Window in hours ending at sim.now().", type="integer"
                        ),
                        _parameter(
                            "window_minutes",
                            "Window in minutes ending at sim.now(), including sub-hour periods.",
                            type="integer",
                        ),
                    ],
                    "responses": {"200": {"description": "Series buckets"}},
                }
            },
            "/api/v1/series/crosstab": {
                "get": {
                    "tags": ["Series"],
                    "summary": "Cross-tabulate two series dimensions",
                    "description": (
                        "Select a window with 'from'/'to' or 'window_hours'; the default is the "
                        "last 24 hours up to sim.now(). Dimensions can also be used as scope "
                        "filters."
                    ),
                    "parameters": [
                        _parameter(
                            "dimension_x",
                            (
                                "Required dimension in `gold.v_feature_bucket`: source, entity, "
                                "metric, "
                                "hora_brt, dow, or tem_jogo."
                            ),
                        ),
                        _parameter(
                            "dimension_y",
                            (
                                "Required dimension in `gold.v_feature_bucket`: source, entity, "
                                "metric, "
                                "hora_brt, dow, or tem_jogo."
                            ),
                        ),
                        _parameter(
                            "metric",
                            "Metric to aggregate. Repeat to return multiple metrics in one scan.",
                        ),
                        _parameter("from", "Window start in ISO 8601 format.", format="date-time"),
                        _parameter("to", "Window end in ISO 8601 format.", format="date-time"),
                        _parameter(
                            "window_hours", "Window in hours ending at sim.now().", type="integer"
                        ),
                        _parameter(
                            "window_minutes",
                            "Window in minutes ending at sim.now(), including sub-hour periods.",
                            type="integer",
                        ),
                        _parameter("limit", "Maximum cells per metric (1–2000).", type="integer"),
                    ],
                    "responses": {
                        "200": {"description": "Cross-tabulation cells"},
                        "422": {"$ref": "#/components/responses/Invalido"},
                    },
                }
            },
            "/health/live": {
                "get": {
                    "tags": ["Health"],
                    "summary": "Check application liveness",
                    "responses": {"200": {"description": "Alive"}},
                }
            },
            "/docs": {
                "get": {
                    "tags": ["Health"],
                    "summary": "Open Swagger UI",
                    "description": (
                        "Public documentation route. Browser navigation does not include an "
                        "Authorization header, so this page must load before a user can select "
                        "Authorize. It exposes the API contract."
                    ),
                    "responses": {"200": {"description": "Swagger UI HTML page"}},
                }
            },
            "/openapi.json": {
                "get": {
                    "tags": ["Health"],
                    "summary": "Get this specification as JSON",
                    "description": (
                        "Public documentation route fetched by Swagger UI before the user "
                        "enters a token."
                    ),
                    "responses": {"200": {"description": "OpenAPI 3.1"}},
                }
            },
            "/health/ready": {
                "get": {
                    "tags": ["Health"],
                    "summary": "Check database readiness",
                    "responses": {
                        "200": {"description": "Ready"},
                        "503": {"description": "Database unavailable"},
                    },
                }
            },
        },
        "components": {
            "securitySchemes": {
                "BearerAuth": {
                    "type": "http",
                    "scheme": "bearer",
                    "description": (
                        "Dashboard Bearer token sent as `Authorization: Bearer <token>`. "
                        "Authentication may be enforced by the application or its configured "
                        "gateway. Ingestion credentials belong to the separate ingestion API. The "
                        "supported loopback demo uses AUTH_REQUIRED=0; do not use its placeholder "
                        "token as a deployment credential."
                    ),
                }
            },
            "responses": {
                "Invalido": {
                    "description": "Invalid parameter",
                    "content": {
                        "application/problem+json": {
                            "schema": {"$ref": "#/components/schemas/Problema"}
                        }
                    },
                },
                "NaoEncontrado": {
                    "description": "Resource not found",
                    "content": {
                        "application/problem+json": {
                            "schema": {"$ref": "#/components/schemas/Problema"}
                        }
                    },
                },
                "NaoAutenticado": {
                    "description": (
                        "Missing or invalid Authorization header in an authenticated deployment."
                    )
                },
                "NaoAutorizado": {
                    "description": ("Token rejected by the configured authorization layer.")
                },
            },
            "schemas": {
                "Evento": event_schema,
                "Problema": {
                    "type": "object",
                    "description": "RFC 7807 problem response.",
                    "properties": {
                        "type": {"type": "string"},
                        "title": {"type": "string"},
                        "status": {"type": "integer"},
                        "detail": {"type": "string"},
                        "instance": {"type": "string"},
                        "field": {
                            "type": "string",
                            "description": "Parameter responsible for rejection, when applicable.",
                        },
                    },
                },
            },
        },
    }
    spec["tags"].append(
        {"name": "Hypotheses", "description": "Explainable results and operator feedback"}
    )
    spec["paths"].update(_hypothesis_paths())
    _aplicar_seguranca(spec)
    return spec


# Routes documented as public. Keep this contract aligned with application and
# gateway authorization configuration. Liveness does not query the database;
# readiness does. Swagger must load before a user can enter a Bearer token.
ROTAS_PUBLICAS = frozenset({"/health/live", "/docs", "/openapi.json"})


def _aplicar_seguranca(spec: dict[str, Any]) -> None:
    """Apply default authentication requirements and 401/403 responses.

    New operations inherit authentication unless explicitly exempted.

    Args:
        spec (dict[str, Any]): Specification updated in place.
    """
    # Global security applies unless an operation overrides it.
    spec["security"] = [{"BearerAuth": []}]

    for caminho, operacoes in spec["paths"].items():
        publica = caminho in ROTAS_PUBLICAS
        for metodo, operacao in operacoes.items():
            if metodo not in {"get", "post", "put", "patch", "delete"}:
                continue
            if publica:
                # An empty list explicitly overrides global authentication.
                operacao["security"] = []
                continue
            operacao.setdefault("responses", {})
            operacao["responses"]["401"] = {"$ref": "#/components/responses/NaoAutenticado"}
            operacao["responses"]["403"] = {"$ref": "#/components/responses/NaoAutorizado"}


def _server_url() -> str:
    """Derive the server URL from the request.

    Return a relative path outside a request context so tests and build tools
    can generate the specification without embedding a deployment address.
    """
    try:
        return request.url_root.rstrip("/")
    except RuntimeError:
        return "/"


SWAGGER_UI = """<!doctype html>
<html lang="en">
  <head>
    <meta charset="utf-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1" />
    <title>Telemetry Platform — Query API</title>
    <link rel="stylesheet" href="https://unpkg.com/swagger-ui-dist@5/swagger-ui.css" />
  </head>
  <body>
    <div id="swagger"></div>
    <script src="https://unpkg.com/swagger-ui-dist@5/swagger-ui-bundle.js"></script>
    <script>
      window.ui = SwaggerUIBundle({
        url: "./openapi.json",
        dom_id: "#swagger",
        deepLinking: true,
        docExpansion: "list",
        defaultModelsExpandDepth: 1,
        // Retain the developer's token across page reloads.
        // Swagger uses localStorage; the dashboard uses per-tab sessionStorage.
        persistAuthorization: true,
      });
    </script>
  </body>
</html>
"""
