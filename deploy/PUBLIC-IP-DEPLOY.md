# Public IP APK Deployment

This project can be deployed without a domain name. Use plain HTTP on the server public IP.

## What users can open

- Download page: `http://YOUR_PUBLIC_IP/`
- APK file: `http://YOUR_PUBLIC_IP/downloads/jileme.apk`
- API health: `http://YOUR_PUBLIC_IP/api/health`

## Server steps

1. Upload the `server/` and `deploy/` directories to the ECS instance.
2. Open `80/TCP` in the ECS security group.
3. In `/opt/auto-bookkeeping/deploy/.env`, use:

```env
APK_FILE_NAME=jileme.apk
APK_VERSION=1.0.0
PIP_INDEX_URL=https://mirrors.aliyun.com/pypi/simple/
PIP_TRUSTED_HOST=mirrors.aliyun.com
```

4. Start the services:

```bash
cd /opt/auto-bookkeeping/deploy
docker compose up -d --build
```

5. Verify from the server:

```bash
curl http://127.0.0.1/
curl http://127.0.0.1/api/health
curl -I http://127.0.0.1/downloads/jileme.apk
```

6. Verify from a browser:

```text
http://YOUR_PUBLIC_IP/
http://YOUR_PUBLIC_IP/downloads/jileme.apk
```

## APK build for public IP

Build the mobile app against the server IP API endpoint:

```powershell
cd mobile
flutter build apk --release --dart-define=API_BASE_URL=http://YOUR_PUBLIC_IP/api --target-platform android-arm64
Copy-Item .\build\app\outputs\flutter-apk\app-release.apk ..\deploy\www\downloads\jileme.apk -Force
Copy-Item .\build\app\outputs\flutter-apk\app-release.apk ..\jileme.APK -Force
```

## Compatibility

- The download page is served at `/`
- The current API is available at `/api/*`
- Older app builds that still call `/summary`, `/transactions`, `/health`, or `/transactions/ingest` continue to work through Nginx compatibility routes
