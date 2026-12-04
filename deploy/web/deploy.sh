#!/usr/bin/env bash
# Flutter Web をビルドして Cloud Run にデプロイする
# 使い方: ./deploy/web/deploy.sh
set -euo pipefail

PROJECT_ID="${PROJECT_ID:-rioviejo-gym-tracker}"
REGION="${REGION:-asia-northeast1}"
SERVICE="${SERVICE:-gym-tracker-web}"

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
DEPLOY_DIR="$ROOT/deploy/web"

cd "$ROOT"
flutter build web --release

rm -rf "$DEPLOY_DIR/public"
cp -R "$ROOT/build/web" "$DEPLOY_DIR/public"

gcloud run deploy "$SERVICE" \
  --project "$PROJECT_ID" \
  --region "$REGION" \
  --source "$DEPLOY_DIR" \
  --allow-unauthenticated \
  --min-instances 0 \
  --max-instances 2 \
  --cpu 1 \
  --memory 256Mi
