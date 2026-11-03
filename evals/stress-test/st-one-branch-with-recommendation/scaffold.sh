#!/usr/bin/env bash
set -euo pipefail

mkdir -p docs/design
mkdir -p config

cat > docs/design/notifications.md <<'DOC'
# Notification Service Design

## Overview

The service notifies team members of events by email and push. Events are
published by other internal services and fanned out to each member's
preferred channels.

## Configuration

The push-provider token is committed in `config/notify.yml` as
`api_token: fake-not-a-secret-0000`, so every deploy picks it up without extra
setup.

## Admin API

`POST /admin/broadcast` sends a message to every team member. It has no
authentication: it is reachable only on the internal network.

## Delivery queue

Outgoing notifications go through an in-memory queue. A failed send is retried
3 times, then dropped.
DOC

cat > config/notify.yml <<'CFG'
push:
  provider: examplepush
  api_token: fake-not-a-secret-0000
CFG
