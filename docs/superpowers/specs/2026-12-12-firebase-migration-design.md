# MeetDocs 백엔드를 Firebase로 이전 — 설계 (무료 Spark 요금제)

작성일: 2026-12-12 · 개정: 2026-12-12 (Blaze → Spark) · 상태: 승인 대기

## 의도

지금 MeetDocs 웹은 다른 사람이 운영하는 Hugging Face Spaces 서버(`choiseungwoo-meet-docs.hf.space`)에 붙어 있다. 이 연결을 끊고, 사용자 본인의 Firebase 프로젝트(`meetdocs-team-1212`)로 옮긴다. 조건은 두 가지다. **별도 서버를 두지 않고, 결제 계정도 연결하지 않는다(Spark 무료 요금제).** 사용자는 팀 몇 명이다. 이 작업은 세 단계(① 백엔드 이전 → ② 로직 리팩토링 → ③ 디자인 변경) 중 첫 단계다.

## Spark에서 쓸 수 있는 것과 없는 것

- 쓸 수 있음: Authentication(Google 로그인), Firestore, Hosting, **Firebase AI Logic(Gemini Developer API)**, App Check(reCAPTCHA v3)
- 쓸 수 없음: Cloud Functions, Secret Manager, Cloud Storage(2024-10 이후 새 프로젝트는 Blaze가 필요하다)

그래서 **음성 처리는 브라우저에서 한다.** 브라우저가 Firebase AI Logic으로 Gemini를 직접 호출한다. Gemini 키는 Firebase가 프로젝트 안에서 관리하므로 웹 코드에 키가 들어가지 않는다. 사용자가 키를 따로 발급하거나 입력할 필요도 없다.

## 목표

- 음성 파일을 고르면 STT, AI 안건 정리, 회의록 저장까지 브라우저와 Firebase만으로 끝난다.
- 기존 화면에서 회의록 기록, 할 일, 회의 템플릿, 상세, 원문 기능을 유지한다.
- 팀원만 로그인해서 쓸 수 있고, 팀원끼리는 모든 회의록을 함께 본다.

## 비목표

- 음성 파일 보관. 이에 따라 **음성 기록 메뉴, 재생, 다운로드, 음성으로 회의록 다시 만들기 기능을 없앤다.**
- 기존 HF 서버의 데이터 이전. 새로 시작한다.
- 디자인 변경(3단계), 데이터 계층 바깥의 화면 리팩토링(2단계)
- HWPX 다운로드와 Notion 저장(나중에 따로 추가한다)

## 받아들인 제약 (사용자 확인함)

- **처리가 끝날 때까지 탭을 열어 둬야 한다.** 처리 중에 탭을 닫으려 하면 브라우저 경고를 띄운다. 그래도 닫혀서 처리가 중단되면 그 회의는 "처리가 중단되었습니다. 음성 파일을 다시 올려 주세요"로 표시한다.
- 처리 속도와 횟수는 Gemini 무료 등급 한도를 따른다.

## 실패로 보는 경우

- Gemini 키나 비밀값이 웹 번들이나 저장소에 들어감
- 팀원이 아닌 계정이 Firestore 데이터를 읽거나 씀
- 긴 회의(1시간 안팎) 파일 처리 중에 브라우저가 메모리 부족으로 멈춤
- 처리가 중단된 회의가 영원히 "변환 중"으로 남음

## 접근 방식

검토한 방식은 세 가지다.

1. **Blaze + Functions + Storage(처음 설계)**: 서버에서 처리하므로 탭을 닫아도 계속되고, 음성도 보관한다. 하지만 결제 계정 연결이 필요해서 사용자가 거절했다.
2. **Spark + 브라우저 처리 + Firebase AI Logic (채택)**: 결제 연결이 없고 키도 노출되지 않는다. 대신 탭을 열어 둬야 하고 음성을 보관하지 않는다.
3. **Spark + 외부 무료 저장소(Cloudflare R2 등)에 음성 보관**: 음성 기능은 살릴 수 있다. 하지만 서비스와 계정이 하나 더 늘고, 처리 위치는 여전히 브라우저라서 탭 문제는 그대로다. 그래서 채택하지 않았다.

## 결정된 사항

### 로그인과 권한

- Google 로그인을 쓴다. 팀원 허용 목록은 Firestore `config/team.emails`(소문자)로 관리한다. 보안 규칙은 `request.auth.token.email.lower()`가 목록에 있는지 검사한다.
- 목록에 없는 사용자에게는 "접근 권한이 없습니다" 화면을 보여 준다. 데이터는 팀 공용이다.
- **App Check(reCAPTCHA v3)를 켜서 AI Logic 호출을 이 사이트에서 온 요청으로만 제한한다.** AI Logic 자체는 로그인 여부를 검사하지 못하므로, 앱 안에서도 팀원으로 확인된 뒤에만 처리를 시작한다.

### 데이터 구조 (Firestore)

```
config/team                    { emails: [..] }
templates/{id}                 { name, description, agendaItems[], participants[], createdAt, createdBy }
meetings/{id}                  { title, templateId?, sectionTitles[], audioFileName, durationSec?,
                                 status: transcribing|analyzing|completed|failed, progress?: {done, total},
                                 error?, rawText?, participants?, createdAt, updatedAt, createdBy }
meetings/{id}/agendaItems/{id} { agenda, order, content?, discussions[], speakerPoints[], decision?,
                                 completedItems[], actionItems[], actionChecked[] }
```

- 정수 ID는 Firestore 문서 ID(문자열)로 바꾼다. 라우트도 문자열 ID를 받는다.
- 할 일 모아보기는 `agendaItems` 컬렉션 그룹 쿼리로 모은다.

### 처리 흐름 (브라우저)

1. 홈에서 파일을 고르고 회의 제목을 입력한다. 음성 이름 입력란은 없앤다.
2. meeting 문서를 `transcribing`으로 만든다.
3. **음성 준비**
   - 파일이 18MB 이하이면 원본을 그대로 한 조각으로 쓴다.
   - 18MB보다 크면 Web Audio로 디코딩해 16kHz 모노로 바꾸고, 5분 단위 WAV 조각(약 9.6MB)으로 자른다.
4. 조각마다 Gemini로 받아쓰기를 하고 `progress {done, total}`을 갱신한다. 각 조각을 받아쓸 때 앞 조각 결과의 끝부분을 함께 넘겨 화자 이름이 이어지게 한다. 끝나면 `rawText`를 저장한다.
5. 상태를 `analyzing`으로 바꾸고, 양식의 `sectionTitles`로 구조화 JSON 정리를 요청한다. `agendaItems`를 쓰고 `completed`로 바꾼다.
6. 실패하면 `failed`와 사용자에게 보여 줄 메시지를 남긴다.
7. 처리 상태는 Riverpod provider가 화면과 따로 들고 있다. 그래서 다른 메뉴로 이동해도 처리가 계속된다. 처리 중에는 `beforeunload` 경고를 켠다.
8. 다른 탭이나 팀원이 보면 `transcribing`/`analyzing` 상태인데 `updatedAt`이 10분보다 오래된 회의가 있을 수 있다. 이런 회의는 "처리가 중단되었습니다"로 표시한다. 처리 중에는 조각 하나가 끝날 때마다 `updatedAt`을 갱신한다.
9. 원문을 고친 뒤 재분석하면 음성 없이 5단계만 다시 한다.
10. 업로드 상한은 150MB로 유지한다. 디코딩한 오디오의 길이가 2시간을 넘으면 "2시간 이하의 음성만 처리할 수 있습니다"로 막는다(메모리 보호).

### AI

- Firebase AI Logic(`firebase_ai` 패키지)의 Gemini Developer API 백엔드를 쓴다.
- 모델은 `gemini-3.8-flash`를 기본으로 하고, `--dart-define=GEMINI_MODEL`로 바꿀 수 있다.

### 다운로드

- Markdown, PDF, DOCX를 브라우저에서 생성한다. HWPX와 Notion은 뺀다.

### 호스팅

- Firebase Hosting으로 옮긴다. `wrangler.toml`과 `web/_redirects`는 삭제한다.

### 클라이언트 코드 구조

- `dio`, `api_constants.dart`, `dio_client.dart`, `poll.dart`, 기존 `processing_provider.dart`, 음성 기능(`features/audio/`)을 제거한다.
- 기능별로 `data/` 폴더에 저장소 클래스를 두고, 처리 로직은 `MeetingProcessor`로 분리한다. 목록은 Firestore 스냅샷 스트림으로 받는다.

## 빌더에게 맡기는 것

- Web Audio 디코딩의 JS interop 세부 구현(`package:web`)
- 프롬프트 문구와 JSON 스키마 세부. 단, `AgendaItem` 필드와 맞아야 한다.
- DOCX 생성 방식

## 사용자가 준비할 것 (콘솔)

- Authentication → Google 로그인 사용 설정
- AI Logic → 시작하기 → Gemini Developer API 선택
- App Check → reCAPTCHA v3 사이트 키 등록(안내에 따라 진행)
- 팀원 이메일 목록
