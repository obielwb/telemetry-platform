"""Validate destination safety and the independently constructed demo payload."""

from __future__ import annotations

import importlib.util
import unittest
from datetime import timedelta
from pathlib import Path
from unittest.mock import patch

MODULE_PATH = Path(__file__).resolve().parents[1] / "seed_demo.py"
SPEC = importlib.util.spec_from_file_location("seed_demo", MODULE_PATH)
assert SPEC and SPEC.loader
seed_demo = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(seed_demo)


class DestinationTests(unittest.TestCase):
    def test_accepts_only_the_explicit_local_public_database(self):
        for host in ("127.0.0.1", "localhost", "[::1]"):
            params = seed_demo.validate_database_url(
                f"postgresql://argus:argus@{host}:55433/argus_public"
            )
            self.assertEqual(params["dbname"], "argus_public")
            self.assertIn(params["hostaddr"], ("127.0.0.1", "::1"))

    def test_rejects_remote_implicit_or_other_database_destinations(self):
        for destination in (
            "postgresql://argus:argus@db.example.com/argus_public",
            "postgresql://argus:argus@127.0.0.1/argus",
            "postgresql://argus:argus@127.0.0.1/argus_public_test",
            "dbname=argus_public",
            "host=/tmp dbname=argus_public",
            "host=localhost,db.example.com dbname=argus_public",
            "host=localhost hostaddr=192.0.2.1 dbname=argus_public",
            "host=localhost dbname=argus_public service=production",
            "postgresql://argus@localhost/argus_public?host=db.example.com",
        ):
            with self.subTest(destination=destination), self.assertRaises(ValueError):
                seed_demo.validate_database_url(destination)

    def test_seed_refuses_an_unsafe_destination_before_connecting(self):
        with patch.object(seed_demo.psycopg, "connect") as connect:
            with self.assertRaises(ValueError):
                seed_demo.seed("postgresql://argus@db.example.com/argus_public")
        connect.assert_not_called()


class SyntheticPayloadTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.payload = seed_demo.build_demo()

    def test_rebuilding_produces_the_same_rows_and_digest(self):
        repeated = seed_demo.build_demo()
        self.assertEqual(self.payload, repeated)
        self.assertEqual(
            seed_demo.payload_digest(self.payload), seed_demo.payload_digest(repeated)
        )
        self.assertEqual(len(self.payload["changes"]), 18147)
        self.assertEqual(len(self.payload["events"]), 480)

    def test_changes_have_unique_keys_and_a_bounded_spike(self):
        identities = [
            (row["table"], tuple(row["pk"].items())) for row in self.payload["changes"]
        ]
        self.assertEqual(len(identities), len(set(identities)))
        signals = [
            row["row"]
            for row in self.payload["changes"]
            if row["table"] == "signal_bucket" and row["row"]["metric"] == "5xx_rate_pct"
        ]
        cutoff = seed_demo.epoch_ms(seed_demo.DEMO_NOW - timedelta(hours=2))
        self.assertTrue(all(row["value"] < 1 for row in signals if row["bts"] < cutoff))
        self.assertTrue(
            all(
                row["value"] > 5
                for row in signals
                if row["bts"] >= cutoff and row["entity"] == "edge-demo-north"
            )
        )
        self.assertTrue(
            all(row["value"] < 1 for row in signals if row["entity"] == "edge-demo-south")
        )

    def test_context_and_sessions_are_explicitly_fictional(self):
        context = {row["table"] for row in self.payload["changes"]}
        self.assertTrue({"live_event", "tsuru_event", "incident_label"}.issubset(context))
        self.assertTrue(
            all(event["event_id"].startswith("demo-") for event in self.payload["events"])
        )
        self.assertTrue(
            all(event["payload"]["synthetic"] for event in self.payload["events"])
        )
        self.assertEqual(
            len({event["session_id"] for event in self.payload["events"]}), 120
        )


if __name__ == "__main__":
    unittest.main()
