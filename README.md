# signalr_flutter

SignalR 통신 테스트를 위한 Flutter 프로젝트입니다.

## 프로젝트 구조

- **루트 폴더**: Flutter 클라이언트 프로젝트입니다.
- **`server_example`**: Dart로 작성된 SignalR 테스트용 서버입니다.

## 시작하기

### 1. 서버 실행

먼저 `server_example` 디렉토리로 이동하여 서버를 실행합니다.

```bash
cd server_example
dart run bin/server_example.dart
```

### 2. 클라이언트(Flutter 앱) 실행

루트 디렉토리에서 Flutter 앱을 실행합니다. 이 프로젝트는 Flutter 3.32.8 버전에서 테스트되었습니다.

```bash
flutter run