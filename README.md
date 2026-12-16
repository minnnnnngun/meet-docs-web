# meet-docs-web

음성 파일을 올리면 AI(Gemini)가 선택한 회의록 양식에 맞춰 안건과 결론을 정리합니다. 기본 양식은 회의 안건, 안건 1~3과 각 결론, 기타 순서로 구성됩니다. 회의 템플릿 화면에서 섹션 제목이 다른 맞춤 양식을 추가할 수 있습니다.

## 구조

- Flutter Web + Riverpod + GoRouter
- Firebase(무료 Spark 요금제): Authentication(Google), Firestore, Hosting, AI Logic(Gemini Developer API), App Check
- 서버가 없습니다. 음성 받아쓰기와 정리는 **브라우저**에서 Firebase AI Logic으로 Gemini를 불러 처리합니다.
  - 3분·14MB 이하 음성은 그대로 보냅니다. 그보다 긴 음성은 16kHz 모노로 바꾸고 1.5초 넘는 무음을 잘라낸 뒤 최대 7분 조각으로 나눠 최대 4개씩 동시에 받아씁니다.
  - (v2) 조각은 브라우저에서 Opus(24Kbps)로 압축해 보냅니다. WAV보다 약 10배 작아 업로드가 빠릅니다. 브라우저가 지원하지 않거나 AI가 형식을 읽지 못하면 WAV로 보냅니다.
  - (v2) 녹음은 모노·32Kbps로 받습니다.
  - Claude 정리의 생각 수준은 `claude-worker/wrangler.toml`의 `CLAUDE_EFFORT`로 정합니다(기본 `medium`).
  - (v3) 조각은 압축이 끝나는 대로 받아쓰기를 시작합니다. 동시 받아쓰기 수는 `--dart-define=TRANSCRIBE_CONCURRENCY=`로 바꿀 수 있습니다(기본 4).
  - (v3) Claude 정리 결과는 생기는 대로 받아, 다 쓴 안건부터 처리 화면에 보여 줍니다.
  - 모델: 받아쓰기는 `gemini-transcribe-1`을 먼저 시도하고 안 되면 `gemini-3.5-flash-lite`, 정리는 `gemini-3.8-flash`. 무료 한도는 모델별로 따로 계산됩니다.
  - 처리 중에는 탭을 열어 두어야 합니다(닫으려 하면 경고가 뜹니다). 10분 넘게 갱신이 없는 회의는 "중단됨"으로 표시됩니다.
  - 음성 파일은 저장하지 않습니다. 원문과 회의록만 Firestore에 남습니다.
- 팀원: Firestore `config/team` 문서의 `emails` 배열(소문자)에 있는 Google 계정은 팀 회의록을 함께 씁니다.
- 체험(게스트): 그 외 Google 계정은 `users/{uid}` 아래 자기 데이터만 보며, 회의록은 하루 3건까지 만들 수 있습니다(`firestore.rules`가 강제).

## 처음 설정 (Firebase 콘솔, 프로젝트 `meetdocs-team-1212`)

1. **Firestore Database → 데이터베이스 만들기**: Standard, 위치 `asia-northeast3`(서울), 프로덕션 모드
2. **Authentication → 로그인 방법 → Google** 사용 설정
3. **AI Logic → 시작하기 → Gemini Developer API**
4. **팀원 등록**: Firestore → 데이터 → 컬렉션 `config` → 문서 ID `team` → 필드 `emails`(배열)에 팀원 이메일을 소문자로 추가
5. **App Check**(권장): App Check → 앱 → 웹 앱에 reCAPTCHA v3 등록 → 사이트 키를 빌드 시 `RECAPTCHA_SITE_KEY`로 넘김. 동작을 확인한 뒤 AI Logic에 대해 "적용(Enforce)"을 켭니다.

## 개발

```bash
flutter pub get
flutter test                                   # 앱 테스트
(cd rules-test && npm i && npm test)           # 보안 규칙 테스트 (Firestore 에뮬레이터)
flutter run -d chrome                          # 실제 Firebase 프로젝트에 연결
```

## 배포

```bash
flutter build web --release   # App Check 사이트 키는 lib/main.dart 기본값
firebase deploy --only firestore,hosting
```

Gemini 모델은 `--dart-define=GEMINI_MODEL=...`로 바꿀 수 있습니다(기본 `gemini-3.8-flash`).
