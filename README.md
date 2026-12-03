# Rakazo Gemini Live voice provider

A patch for self-hosted [Rakazo](https://rakazo.com) that adds a **Gemini Live** voice
provider: full-duplex voice sessions with Google's Gemini Live API, wired through Rakazo's
existing provider-neutral voice connection (no new environment variables, no registry push,
no source editing by hand).

Upstream pull request: `firesareba/rakazo#1` -> `elie222/rakazo` (same branch).

## What it adds

- A `gemini-live` voice provider, listed in **Voice settings** beside the existing
  providers (ElevenLabs, OpenAI, Cartesia, Fish Audio, ...). Connect it with a Google AI
  Studio API key (`aistudio.google.com/apikey`), pick a voice (Aoede, Charon, Fenrir, Kore,
  Leda, Orion, Orus, Puck, Zephyr) and a model (`gemini-3.1-flash-live-preview`,
  `gemini-3.8-live`, `gemini-3.8-live-extended-thinking`).
- On the provider layer:
  - a **live duplex session** capability: microphone audio (16 kHz mono PCM16) streams up,
    spoken audio streams back, with interruption, transcripts and turn events;
  - a one-shot **speech** path (text in, WAV out) built on the same session machinery.
- The connection, credential storage, key validation and usage path are the generic voice
  ones. Nothing else about Rakazo changes.

Not yet included: the in-app duplex call route and screens (a follow-up). This patch ships
the provider, the live-session contract and the registration end to end.

## Requirements

- A Rakazo self-host installed with the published images (`docker-compose.images.yml`
  plus `.env`). Source builds can apply the patch series directly.
- Docker with the Compose plugin, `git`, and network access to GitHub (the patch is cloned
  from the fork branch at install time).
- A multi-architecture build; arm64 and amd64 hosts are both fine.

## Install (one command)

```bash
curl -fsSL https://raw.githubusercontent.com/firesareba/rakazo-gemini-live/main/install.sh | bash
```

The script:

1. finds your Rakazo images-compose install (`RAKAZO_DIR` or common locations),
2. clones the patched branch (shallow) into `.rakazo-build` under your install directory,
3. builds the patched app image locally and tags it,
4. backs up `.env` to `.env.pre-gemini-live` and points the install at the local image,
5. recreates the stack with `compose up -d --pull never`, and health-checks the gateway.

It writes nothing outside the install directory and never moves your `.env` secrets into
output or git.

## Use

1. Restart and open Rakazo. In **Voice settings**, connect a new voice provider.
2. Choose **Gemini Live**, paste your Google AI Studio key, pick a voice and a model.
3. Save. The provider is now a connection every bot can use, like any other voice provider.

## Roll back

```bash
cd <rakazo install dir>
mv .env.pre-gemini-live .env
mv docker-compose.images.yml.pre-gemini-live docker-compose.images.yml
docker compose --env-file .env -f docker-compose.images.yml up -d
```

That restores the published image tag; nothing else was changed.

## Plain HTTP connectors

The patch also honors `MCP_ALLOW_HTTP=true` (set by the installer): plain HTTP MCP and
connector URLs are accepted on any host, private or public. Without it the originalHTTPS
The patch also honors `MCP_ALLOW_HTTP=true` (set by the installer): plain HTTP MCP and
connector URLs are accepted on any host, private or public. Without it the original
HTTPS refusals apply unchanged. Delete the line from `.env` to restore them.

## Re-run / update

The script is idempotent. Re-run it to rebuild from the latest branch (the default image tag
carries a timestamp, so your `.env.pre-gemini-live` backup always matches the prior run).
To pin the tag yourself, set `RAKAZO_IMAGE_TAG`.

## Patches as a reviewable series

`patches/` holds the change as one commit per concept, generated against upstream `main`.
Apply them to your own checkout with `git am`:

```bash
git clone https://github.com/elie222/rakazo.git && cd rakazo
git am ../patches/*.patch
```

## License

Rakazo is Apache-2.0. This repository contains only the patch series and install script, no
vendored Rakazo source.