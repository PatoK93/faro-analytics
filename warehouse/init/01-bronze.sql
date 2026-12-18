-- Bronze layer: events exactly as they arrived, one row per message (UC-193). Silver and gold are built by dbt.
-- Capa bronce: los eventos tal como llegaron, una fila por mensaje (UC-193). Plata y oro las arma dbt.
create schema if not exists raw;

create table if not exists raw.booking_events (
    message_id     uuid primary key,          -- idempotency key: loading twice changes nothing (NFR-101) / clave de idempotencia
    queue          text        not null,
    type           text        not null,
    version        integer     not null,
    tenant_id      uuid        not null,
    correlation_id text,
    sent_at        timestamptz not null,
    payload        jsonb       not null,
    loaded_at      timestamptz not null default now()
);

create database metabase;
