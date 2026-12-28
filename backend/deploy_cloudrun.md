# Deploying Mahayudha Backend to Google Cloud Run

The `backend/` service provides:
- `GET /health` — health and SFX capability check
- `POST /api/rooms` — create a 6-character friendly battle room
- `GET /api/rooms/{code}` — inspect room status and players
- `POST /api/rooms/{code}/join` — register Player 2 into a room
- `WS /ws/{code}/{player_id}` — real-time bidirectional 2-player match sync
- `POST /api/sfx/generate` — optional AI SFX proxy using `SFX_API_KEY` (gracefully falls back to procedural audio when unset)

## Prerequisites

- Google Cloud CLI (`gcloud`) signed in to your account
- A GCP project ID (`PROJECT_ID`) with Cloud Run & Cloud Build APIs enabled (or a Starter Tier project)
- Optional: An SFX provider API key (e.g. ElevenLabs) if you want AI-generated sound effects

## 1. Set your target project and region

```bash
export PROJECT_ID="your-gcp-project-id"
export REGION="us-east1"
export SERVICE_NAME="mahayudha-backend"
```

## 2. Deploy to Cloud Run from source

Note: `--session-affinity` keeps WebSocket room connections sticky, `--timeout=3600` supports long friendly battles, and `--max-instances=1` ensures both players land on the same in-memory room store. (For multi-instance horizontal scaling later, move `RoomManager` state to Redis/Memorystore or Firestore.)

```bash
CLOUDSDK_CORE_INTERACTIVE_UX_STYLE=OFF gcloud run deploy "${SERVICE_NAME}" \
  --source="./backend" \
  --project="${PROJECT_ID}" \
  --region="${REGION}" \
  --allow-unauthenticated \
  --port=8080 \
  --min-instances=0 \
  --max-instances=1 \
  --concurrency=80 \
  --timeout=3600 \
  --session-affinity \
  --quiet
```

## 3. (Optional) Configure AI SFX API Key

Without `SFX_API_KEY`, `/api/sfx/generate` returns HTTP `503` with `{"fallback": "procedural", "reason": "SFX_API_KEY not configured"}` so clients smoothly use procedural sound effects.

To enable server-side AI SFX generation (example: ElevenLabs):

```bash
CLOUDSDK_CORE_INTERACTIVE_UX_STYLE=OFF gcloud run services update "${SERVICE_NAME}" \
  --project="${PROJECT_ID}" \
  --region="${REGION}" \
  --update-env-vars="SFX_API_PROVIDER=elevenlabs,SFX_API_KEY=your_api_key_here" \
  --quiet
```

For production security, prefer storing `SFX_API_KEY` in Google Secret Manager and mounting it with `--update-secrets="SFX_API_KEY=mahayudha-sfx-key:latest"`.

## 4. Verify deployment

```bash
SERVICE_URL=$(gcloud run services describe "${SERVICE_NAME}" \
  --project="${PROJECT_ID}" \
  --region="${REGION}" \
  --format="value(status.url)" \
  --quiet)

curl -sS "${SERVICE_URL}/health"
```

## 5. Connect Desktop & Android APK clients

In **Mahayudha**:
- Open **Audio / API Settings** (Main Menu) or **Friendly Battle** lobby
- Paste `${SERVICE_URL}` (e.g. `https://mahayudha-backend-xxxx.us-east1.run.app`) into **Backend Server URL**
- Save (stored in `user://net_config.cfg`), or pass `MAHAYUDHA_BACKEND_URL` as an environment variable
- Player 1 clicks **Create Room** -> shares the 6-character code (e.g. `MAHA42`)
- Player 2 enters the code -> clicks **Join Room** -> both duel live!

## Local development

```bash
cd backend
pip install -r requirements.txt
uvicorn main:app --host 0.0.0.0 --port 8080 --reload
```

Run automated tests:

```bash
python3 -m unittest backend/test_backend.py -v
```
