"""Bronze loader (UC-193).

EN: Reads message envelopes (from the Service Bus queue or from a JSONL file of samples), checks them and inserts them into raw.booking_events.
    The insert is idempotent on message_id (NFR-101): the bus delivers at least once, so a message can arrive twice and the second copy is ignored.
    A message is completed on the bus only after its rows are committed, so a crash in between means redelivery, never loss.
ES: Lee sobres de mensaje (de la cola de Service Bus o de un archivo JSONL de ejemplo), los valida y los inserta en raw.booking_events.
    El insert es idempotente por message_id (NFR-101): el bus entrega al menos una vez, así que un mensaje puede llegar dos veces y la segunda copia se ignora.
    Un mensaje se completa en el bus solo después de confirmar sus filas: una caída en el medio significa reentrega, nunca pérdida.
"""

from __future__ import annotations

import json
import uuid
from dataclasses import dataclass
from datetime import datetime
from pathlib import Path
from typing import Any

EXPECTED_TYPE = "BookingStatusChanged"
EXPECTED_VERSION = 1

INSERT_SQL = """
insert into raw.booking_events (message_id, queue, type, version, tenant_id, correlation_id, sent_at, payload)
values (%s, %s, %s, %s, %s, %s, %s, %s::jsonb)
on conflict (message_id) do nothing
"""


class PoisonMessageError(ValueError):
    """The message can never be loaded (unknown type or version, unreadable body): dead-letter it, do not retry. / El mensaje nunca podrá cargarse: a dead-letter, sin reintentos."""


@dataclass(frozen=True)
class BronzeRow:
    message_id: uuid.UUID
    queue: str
    type: str
    version: int
    tenant_id: uuid.UUID
    correlation_id: str | None
    sent_at: datetime
    payload: str

    def as_params(self) -> tuple[Any, ...]:
        return (self.message_id, self.queue, self.type, self.version, self.tenant_id, self.correlation_id, self.sent_at, self.payload)


def parse_envelope(body: str, queue: str) -> BronzeRow:
    """Turn the JSON body of a Faro MessageEnvelope into a bronze row. / Convierte el cuerpo JSON de un MessageEnvelope de Faro en una fila de bronce."""
    try:
        envelope = json.loads(body)
        message_type = envelope["type"]
        version = int(envelope["version"])
        payload = json.loads(envelope["payload"])
        row = BronzeRow(
            message_id=uuid.UUID(envelope["messageId"]),
            queue=queue,
            type=message_type,
            version=version,
            tenant_id=uuid.UUID(envelope["tenantId"]),
            correlation_id=envelope.get("correlationId"),
            sent_at=datetime.fromisoformat(envelope["sentAt"]),
            payload=json.dumps(payload, separators=(",", ":")),
        )
    except (KeyError, TypeError, ValueError) as error:
        raise PoisonMessageError(f"Unreadable envelope: {error}") from error
    if not isinstance(payload, dict):
        raise PoisonMessageError("The payload is not a JSON object.")
    if message_type != EXPECTED_TYPE or version != EXPECTED_VERSION:
        raise PoisonMessageError(f"Unsupported message {message_type} v{version}.")
    return row


def load_rows(connection: Any, rows: list[BronzeRow]) -> int:
    """Insert the rows and return how many were new. The caller commits. / Inserta las filas y devuelve cuántas eran nuevas. El llamador confirma."""
    inserted = 0
    with connection.cursor() as cursor:
        for row in rows:
            cursor.execute(INSERT_SQL, row.as_params())
            inserted += cursor.rowcount
    return inserted


def read_fixtures(path: Path, queue: str) -> list[BronzeRow]:
    """Sample events: one envelope per line, the same body the bus carries. / Eventos de ejemplo: un sobre por línea, el mismo cuerpo que lleva el bus."""
    return [parse_envelope(line, queue) for line in path.read_text(encoding="utf-8").splitlines() if line.strip()]


def drain_service_bus(connection_string: str, queue: str, connection: Any, max_messages: int = 10000, wait_seconds: int = 5) -> tuple[int, int]:
    """Empty the queue into bronze. Returns (messages read, rows inserted). / Vacía la cola hacia bronce. Devuelve (mensajes leídos, filas insertadas)."""
    from azure.servicebus import ServiceBusClient  # imported here so the unit tests need no Service Bus SDK / acá para que los tests unitarios no necesiten el SDK

    read = inserted = 0
    with ServiceBusClient.from_connection_string(connection_string) as client, client.get_queue_receiver(queue_name=queue) as receiver:
        while read < max_messages:
            messages = receiver.receive_messages(max_message_count=100, max_wait_time=wait_seconds)
            if not messages:
                break
            good, rows = [], []
            for message in messages:
                try:
                    rows.append(parse_envelope(b"".join(message.body).decode("utf-8"), queue))
                    good.append(message)
                except PoisonMessageError as error:
                    receiver.dead_letter_message(message, reason="PoisonMessage", error_description=str(error))
            inserted += load_rows(connection, rows)
            connection.commit()
            for message in good:
                receiver.complete_message(message)
            read += len(messages)
    return read, inserted
