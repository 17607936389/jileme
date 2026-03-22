# 记了么

一个基于 Flutter + Android 通知监听 + FastAPI 的自动记账项目。

## 当前保留的正确方案

- 手机 App 联网版只走公网 IP
- 服务器只走 HTTP `80`
- 下载页地址：`http://你的公网IP/`
- APK 下载地址：`http://你的公网IP/downloads/jileme.apk`
- API 基地址：`http://你的公网IP/api`

不再使用域名、HTTPS、Certbot 相关配置。

## 目录

```text
mobile/   Flutter Android 客户端
server/   FastAPI + SQLite 后端
deploy/   Docker Compose + Nginx 公网 IP 部署
```

## 本地启动后端

Windows PowerShell:

```powershell
cd server
python -m venv .venv
.venv\Scripts\Activate.ps1
pip install -r requirements.txt
uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```

健康检查：

```text
http://127.0.0.1:8000/health
```

## 本地联调手机包

```powershell
adb reverse tcp:8001 tcp:8000
$env:FLUTTER_STORAGE_BASE_URL="https://storage.flutter-io.cn"
$env:PUB_HOSTED_URL="https://pub.flutter-io.cn"
cd mobile
flutter run --dart-define=API_BASE_URL=http://127.0.0.1:8001 --target-platform android-arm64
```

## 公网 IP 部署

服务器安全组至少放行：

- `80/TCP`

服务器上的 `deploy/.env`：

```env
APK_FILE_NAME=jileme.apk
APK_VERSION=1.0.0
PIP_INDEX_URL=https://mirrors.aliyun.com/pypi/simple/
PIP_TRUSTED_HOST=mirrors.aliyun.com
```

启动：

```bash
cd /opt/auto-bookkeeping/deploy
docker compose up -d --build
docker compose ps
```

验证：

```bash
curl http://127.0.0.1/api/health
curl -I http://127.0.0.1/downloads/jileme.apk
```

对外访问：

```text
http://你的公网IP/
http://你的公网IP/downloads/jileme.apk
http://你的公网IP/api/health
```

## 打联网正式包

一键脚本：

```powershell
powershell -ExecutionPolicy Bypass -File deploy\build-public-ip-release.ps1 -PublicIp 47.113.199.251
```

脚本会同时更新：

- `deploy/www/downloads/jileme.apk`
- `jileme.APK`

手动打包也可以：

```powershell
cd mobile
flutter build apk --release --dart-define=API_BASE_URL=http://47.113.199.251/api --target-platform android-arm64
Copy-Item .\build\app\outputs\flutter-apk\app-release.apk ..\deploy\www\downloads\jileme.apk -Force
Copy-Item .\build\app\outputs\flutter-apk\app-release.apk ..\jileme.APK -Force
```

## 说明

- 当前下载页根路径 `/` 是静态下载页
- 当前后端接口统一在 `/api/*`
- 为兼容旧包，Nginx 仍保留 `/health`、`/summary`、`/transactions`、`/transactions/ingest` 直通代理
