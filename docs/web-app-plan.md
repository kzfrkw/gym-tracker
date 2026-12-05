# Web版 Gym Tracker 計画書

iOS アプリ（無料プロビジョニングで7日ごとに失効）の代わりの入口として、**既存の Flutter コードを Flutter Web でビルドし、Cloud Run で配信する**。

## 1. 方針

- TypeScript で別実装する案と比較し、**Flutter Web を採用**（2026-12-05）
  - 理由: コードを1つに保てる（機能追加が1回で済む）、Firestore への読み書きが iOS と同じコードなのでデータ互換の心配がない
  - 不満（初回ロードの重さ・操作感）が大きければ、その時点で TS 版を検討する
- データソースは既存の Firestore（プロジェクト `rioviejo-gym-tracker`）をそのまま使う
  - 同じ Google アカウントでログインすれば uid が同じ → 既存データがそのまま見える
  - セキュリティルール（`request.auth.uid == userId`）は変更不要

```
iPhone Safari / PC ブラウザ
   │  ① HTML/JS 取得
   ▼
Cloud Run (asia-northeast1)  ── nginx が build/web を配信するだけ

ブラウザ ──② Google ログイン（ポップアップ）──▶ Firebase Auth（既存）
ブラウザ ──③ 読み書き（ルールで保護）──▶ Firestore（既存） ◀── iOS アプリ（既存）
```

## 2. Web 対応でコードに入れた変更

| ファイル | 変更 |
|---------|------|
| `lib/repositories/auth_repository.dart` | Web では `google_sign_in`（v7 の `authenticate()` が Web 非対応）を使わず、`FirebaseAuth.signInWithPopup` でログイン |
| `web/index.html`, `web/manifest.json` | アプリ名・説明を Gym Tracker に |
| `pubspec.yaml`（`flutter_launcher_icons`） | Web アイコンも `assets/icon/icon.png` から生成 |

それ以外（models / repositories / providers / screens）は変更なしで Web ビルドが通る。
`shared_preferences`（ドラフト保存）は Web では localStorage に保存される（端末ごと）。

## 3. デプロイ構成

**公開URL: https://gym-tracker-web-791946874861.asia-northeast1.run.app**（2026-12-05 初回デプロイ済み）

| 項目 | 内容 |
|------|------|
| ファイル | `deploy/web/`（`Dockerfile`, `default.conf.template`, `deploy.sh`） |
| ビルド | **ローカルで** `flutter build web --release`（`lib/firebase_options.dart` が git 管理外のため、Cloud Build 上ではビルドしない） |
| イメージ | `nginx:alpine` に `build/web` をコピーするだけ。`PORT` 環境変数で待ち受け |
| Cloud Run | サービス名 `gym-tracker-web`、`asia-northeast1`、min 0 / max 2、256Mi、未認証アクセス許可（認可は Firestore ルール） |
| キャッシュ | `index.html` / `main.dart.js` 等は `no-cache`（更新が即反映）、`canvaskit/` は長期キャッシュ |
| コスト | 個人利用ならほぼ無料枠内。念のため GCP の予算アラート（例: 月500円）を設定 |

### 初回セットアップ手順

1. gcloud CLI をインストールしてログイン
   ```bash
   brew install --cask google-cloud-sdk
   gcloud auth login
   gcloud config set project rioviejo-gym-tracker
   ```
2. プロジェクトに課金アカウントを紐付け（Cloud Run に必要。Firebase の Blaze プランへの切り替えと同じ）
3. API を有効化
   ```bash
   gcloud services enable run.googleapis.com cloudbuild.googleapis.com artifactregistry.googleapis.com
   ```
4. デプロイ
   ```bash
   ./deploy/web/deploy.sh
   ```
5. 表示された URL（`https://gym-tracker-web-xxxx.asia-northeast1.run.app`）のドメインを、Firebase Console → Authentication → 設定 → **承認済みドメイン** に追加
6. iPhone の Safari で開いてログイン → 共有メニューから「ホーム画面に追加」

2回目以降は `./deploy/web/deploy.sh` だけ。

初回セットアップで実施済みのこと（2026-12-05）:
- 課金アカウント「古川恵三」を紐付け（Blaze プラン）、予算アラート月500円（50% / 100% で通知）
- Cloud Build 用に Compute Engine 既定サービスアカウントへ `roles/run.builder` を付与（新しいプロジェクトでは既定で権限がないため）
- 承認済みドメインに Cloud Run のドメインを追加

## 4. 既知のリスク・課題

- **iPhone のホーム画面アプリ（standalone）でのログイン**: ポップアップ認証が不安定な場合がある
  - まずは Safari のタブで一度ログイン（ログイン状態は IndexedDB に保存されるので基本的に再ログイン不要）
  - だめなら `signInWithRedirect` + 自ドメインでの `/__/auth/*` リバースプロキシ（Firebase 公式の Safari 対策）。独自ドメインが必要になる
- **初回ロードが重い**（CanvasKit 等で数MB）。2回目以降はキャッシュされる
- **【対応済み 2026-12-05】iPhone で Firestore の結果が約30秒遅れる**
  - 症状: iPhone の Safari / Chrome（WebKit）で、画面表示まで最大40秒程度かかる（Mac の Chrome では1秒程度）
  - 原因: Firestore の WebChannel（ストリーミング受信）の応答が WebKit 内で溜め込まれ、約30秒ごとの通信の区切りまでアプリに渡らない。Safari Web インスペクタで、問い合わせ送信は即完了・受信用 `channel` が 30秒・フォント取得はデータ到着直後、を確認
  - 対応: Web のみ `webExperimentalForceLongPolling: true`（`lib/repositories/firestore_config.dart`、`main.dart` で初期化直後に呼ぶ）
- **絵文字は使わない**: Flutter Web は絵文字表示時にカラー絵文字フォントを外部取得・処理するため、UI のアイコンは Material Icons を使う
- **月・日の範囲検索のタイムゾーン**: `WorkoutSessionRepository.getByMonth/getByDate` は `Z` なしのローカル時刻文字列で、UTC（`Z` 付き）で保存された `date` と文字列比較している。JST だと月初・日の変わり目で最大9時間ずれる可能性あり（iOS 版と共通の既存課題）

## 5. 今後やること

- [x] ローカル（`flutter build web` → http.server）でログインし、既存データが表示されることを確認（Chrome）
- [x] 初回デプロイ（§3）
- [ ] iPhone Safari で記録 → iOS アプリ・PC から同じデータが見えることを確認
- [ ] セッション中のブラウザ離脱対策（`PopScope` の確認ダイアログ。scope.md #13 と共通）
- [ ] 必要なら Firestore のオフライン永続化を Web でも有効化（電波の弱いジム対策）
