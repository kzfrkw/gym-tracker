# Flutter Web のビルド成果物（public/）を nginx で配信するだけのイメージ
# ビルドはローカルの deploy/web/deploy.sh で行う（firebase_options.dart が git 管理外のため）
FROM nginx:1.27-alpine

# Cloud Run は PORT 環境変数で待ち受けポートを渡す
ENV PORT=8080
COPY default.conf.template /etc/nginx/templates/default.conf.template
COPY public/ /usr/share/nginx/html/
