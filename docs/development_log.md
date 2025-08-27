# 개발 로그

## 1. 프로젝트 개요
Flutter Web과 SignalR을 사용한 실시간 통신 테스트 프로젝트입니다. 이 프로젝트는 Flutter 웹에서 SignalR 허브와 연결하여 간단한 채팅 기능(메시지 송수신)을 구현하여 동작을 확인하기 위한 목적으로 만들어졌습니다.

## 2. 환경 설정
- Flutter Web 지원 활성화:
```bash
fvm flutter config --enable-web
```
- pubspec.yaml에 추가된 의존성:
  - signalr_core: SignalR 클라이언트 라이브러리
  - logging: 로깅을 위한 라이브러리
참조: [`pubspec.yaml`](pubspec.yaml:1)

## 3. 구현 내용
- UI (파일: [`lib/main.dart`](lib/main.dart:1))
  - 기본 채팅 UI: 메시지 목록(ListView), 입력란(TextField), 전송 버튼(Button)을 포함합니다.
- SignalR 연결 및 메시지 송수신
  - HubConnection을 사용해 `http://localhost:5000/chatHub`에 연결합니다.
  - 메시지 전송: 클라이언트에서 서버의 SendMessage 메서드를 invoke로 호출 (예: `SendMessage`)
  - 메시지 수신: 서버에서 호출하는 `ReceiveMessage` 이벤트를 수신하여 메시지 목록에 추가합니다.
- 연결 상태 시각화 및 로깅
  - 연결 상태(Connected, Connecting..., Reconnecting..., Disconnected/Connection Failed)를 앱바에서 색상 및 아이콘으로 표시합니다.
  - logging 패키지로 정보/경고/오류를 기록하도록 설정되어 있습니다.

### 주요 참고 지점
- 코드를 확인하려면: [`lib/main.dart`](lib/main.dart:1)
- 의존성 확인: [`pubspec.yaml`](pubspec.yaml:1)

작성일: 2025-08-27T07:28:50Z
## 4. Dart WebSocket 서버 구현

- **프로젝트 위치**: `@server_example`
- **핵심 로직**: `shelf`와 `shelf_web_socket`을 사용하여 SignalR의 메시지 브로드캐스팅 동작을 모방하는 WebSocket 서버 구현.
- **실행 방법**: `@server_example` 디렉터리에서 `dart run` 명령으로 서버를 실행할 수 있음을 명시.
- **주요 파일**: [`@server_example/bin/server_example.dart`](@server_example/bin/server_example.dart)

### SignalR 호환성 수정

- **Negotiate 엔드포인트**: SignalR 클라이언트의 초기 연결 요청을 처리하기 위해 `/chathub/negotiate` 경로에 `POST` 핸들러를 추가했습니다. 이 핸들러는 클라이언트에 사용될 임시 `connectionId`를 포함한 JSON 응답을 반환합니다 (예: `{ "connectionId": "<uuid>" }`).
- **CORS 지원**: 브라우저의 교차 출처 정책 오류를 해결하기 위해 모든 응답에 CORS(Cross-Origin Resource Sharing) 헤더를 추가하는 미들웨어를 구현했습니다. 이 미들웨어는 Origin 허용, 허용 메서드 및 허용 헤더를 설정하여 웹 클라이언트가 서버에 접근할 수 있도록 합니다.
- **의존성 추가**: `connectionId` 생성을 위해 `uuid` 패키지를 [`server_example/pubspec.yaml`](server_example/pubspec.yaml:1)에 추가했습니다.

작성일: 2025-08-27T07:35:24Z

## 5. SignalR Negotiation Fix

### 문제점
SignalR 클라이언트가 서버와의 연결 과정에서 404 오류가 발생했습니다. 구체적으로 클라이언트가 `/chatHub/negotiate` 엔드포인트에 POST 요청을 보냈지만, 서버에서 해당 요청을 처리하는 핸들러가 없어 404 Not Found 오류가 반환되었습니다.

### 해결방안
서버 코드([`server_example/bin/server_example.dart`](server_example/bin/server_example.dart:1))에서 다음과 같은 수정을 적용했습니다:

1. **POST `/chatHub/negotiate` 핸들러 추가**: SignalR 클라이언트의 초기 협상(negotiation) 요청을 처리하는 새로운 라우트 핸들러를 추가했습니다. 이 핸들러는 클라이언트에게 유효한 SignalR 협상 응답을 제공합니다.
   - 응답 형식: `connectionId`와 `availableTransports` 정보를 포함한 JSON
   - 예시: `{"connectionId": "uuid-value", "availableTransports": [{"transport": "WebSockets", "transferFormats": ["Text", "Binary"]}]}`

2. **WebSocket 엔드포인트 업데이트**: 성공적인 협상 후 클라이언트의 요청에 맞춰 WebSocket 엔드포인트를 `GET /chatHub`로 업데이트했습니다.

### 결과
이러한 수정을 통해 SignalR 클라이언트가 서버와 정상적으로 협상 과정을 완료하고 WebSocket 연결을 설정할 수 있게 되었습니다. 404 오류가 해결되어 클라이언트와 서버 간의 실시간 통신이 가능해졌습니다.

작성일: 2025-08-27T07:59:04Z

## 6. SignalR Message Framing Fix

### 문제점
서버에서 `FormatException`이 발생했습니다. 클라이언트로부터 받은 초기 JSON 핸드셰이크 메시지를 올바르게 파싱하지 못했기 때문입니다. 서버가 SignalR 프로토콜의 메시지 프레이밍을 처리하지 못했는데, 이 프로토콜은 레코드 구분자 문자(`\u001e`)를 사용합니다.

### 해결방안
[`server_example/bin/server_example.dart`](server_example/bin/server_example.dart:1)의 WebSocket 메시지 핸들러를 다음과 같이 업데이트했습니다:

1. **메시지 분할 처리**: 들어오는 데이터 스트림을 `\u001e` 구분자로 분할하도록 수정했습니다.
2. **핸드셰이크 메시지 처리**: 초기 핸드셰이크 메시지를 후속 데이터 메시지와 별도로 올바르게 식별하고 처리하도록 했습니다.
3. **프로토콜 준수**: 나가는 메시지도 프로토콜을 준수하기 위해 구분자로 종료되도록 했습니다.

### 결과
이 수정을 통해 서버가 SignalR 프로토콜의 메시지 프레이밍 규칙을 올바르게 처리할 수 있게 되었습니다. `FormatException` 오류가 해결되어 클라이언트와 서버 간의 안정적인 SignalR 통신이 가능해졌습니다.

작성일: 2025-08-27T08:02:38Z