"""Unit tests of the bronze loader (UC-193, NFR-101). No database, no Service Bus. / Tests unitarios del cargador de bronce. Sin base ni Service Bus."""

import json
from pathlib import Path

import pytest

from faro_analytics.ingest import PoisonMessageError, load_rows, parse_envelope, read_fixtures

FIXTURES = Path(__file__).parent.parent / "fixtures" / "events.jsonl"


def envelope(**changes):
    body = {
        "messageId": "7f1c1f43-0c4e-4f7e-9a53-0d2f5ad6f001",
        "type": "BookingStatusChanged",
        "version": 1,
        "tenantId": "11111111-1111-1111-1111-111111111111",
        "correlationId": "abc",
        "payload": json.dumps({"status": "Confirmed", "total": 100.0}),
        "sentAt": "2026-12-18T12:00:00+00:00",
    }
    body.update(changes)
    return json.dumps(body)


def test_a_valid_envelope_becomes_a_bronze_row():
    row = parse_envelope(envelope(), "analytics.events")
    assert str(row.message_id) == "7f1c1f43-0c4e-4f7e-9a53-0d2f5ad6f001"
    assert json.loads(row.payload)["status"] == "Confirmed"


@pytest.mark.parametrize(
    "bad",
    [
        "not json",
        envelope(type="SomethingElse"),
        envelope(version=2),
        envelope(payload="[1]"),
        envelope(messageId="nope"),
    ],
)
def test_a_message_that_can_never_load_is_poison(bad):
    with pytest.raises(PoisonMessageError):
        parse_envelope(bad, "analytics.events")


def test_every_sample_event_is_loadable_and_ids_are_unique():
    rows = read_fixtures(FIXTURES, "analytics.events")
    assert len(rows) > 100
    assert len({row.message_id for row in rows}) == len(rows)


class FakeCursor:
    def __init__(self, seen):
        self.seen, self.rowcount = seen, 0

    def __enter__(self):
        return self

    def __exit__(self, *exc):
        return False

    def execute(self, _sql, params):
        message_id = params[0]
        self.rowcount = 0 if message_id in self.seen else 1  # what "on conflict do nothing" reports / lo que informa "on conflict do nothing"
        self.seen.add(message_id)


class FakeConnection:
    def __init__(self):
        self.seen = set()

    def cursor(self):
        return FakeCursor(self.seen)


def test_loading_the_same_messages_twice_inserts_them_once():
    rows = read_fixtures(FIXTURES, "analytics.events")
    connection = FakeConnection()
    assert load_rows(connection, rows) == len(rows)
    assert load_rows(connection, rows) == 0
