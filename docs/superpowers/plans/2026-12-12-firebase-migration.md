# MeetDocs Firebase(Spark) 이전 구현 계획

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** HF Spaces 백엔드를 끊는다. Spark 요금제의 Firebase(Auth, Firestore, Hosting, AI Logic, App Check)와 브라우저 처리만으로 음성 → STT → 안건 정리 → 회의록 관리를 동작하게 한다.

**Architecture:** 화면은 기능별 저장소 클래스를 통해 Firestore에 접근하고, 스냅샷 스트림을 구독한다. 음성 처리는 브라우저의 `MeetingProcessor`가 맡는다. 순서는 `AudioPreparer`로 조각내기 → `AiClient`(Firebase AI Logic)로 받아쓰기 → 정리 → meeting 문서에 쓰기다. 접근 제어는 `config/team.emails` 허용 목록과 보안 규칙으로 한다.

**Tech Stack:** Flutter Web 3.50 / Dart 3.14, Riverpod 2, GoRouter. 패키지는 firebase_core, firebase_auth, cloud_firestore, firebase_ai, firebase_app_check, web, pdf, archive를 쓴다. 테스트는 flutter_test, fake_cloud_firestore, firebase_auth_mocks를 쓰고, 규칙 테스트는 `rules-test/`(Node, vitest, @firebase/rules-unit-testing, Firestore 에뮬레이터)에서 한다.

**Spec:** `docs/superpowers/specs/2026-12-12-firebase-migration-design.md`

## Global Constraints

- Firebase 프로젝트 ID: `meetdocs-team-1212`. Firestore 위치: `asia-northeast3`.
- 결제가 필요한 기능(Functions, Storage, Secret Manager)은 쓰지 않는다.
- 업로드 상한 150MB(150 * 1024 * 1024). 허용 확장자: webm, m4a, mp3, wav, ogg, opus, aac, mp4.
- 18MB(18 * 1024 * 1024) 이하 파일은 원본 한 조각으로 보낸다. 18MB를 넘으면 16kHz 모노 WAV, 300초 단위 조각으로 나눈다. 디코딩한 길이가 7200초를 넘으면 "2시간 이하의 음성만 처리할 수 있습니다"로 거부한다.
- meeting `status` 값은 정확히 `transcribing | analyzing | completed | failed`만 쓴다. "중단됨"은 저장하지 않는다. 처리 중 상태이면서 `updatedAt`이 10분보다 오래되면 화면에서 중단된 것으로 판단한다.
- Gemini 모델: `String.fromEnvironment('GEMINI_MODEL', defaultValue: 'gemini-2.5-flash')`
- 팀원 이메일은 소문자로 저장하고 비교한다.
- 사용자에게 보이는 문구는 한국어로, 동작 이름으로 쓴다. 화면 레이아웃과 스타일은 이번에 바꾸지 않는다.

## Review Focus

1. **처리 중 탭을 닫음**: meeting이 `transcribing`에 남는다. → 10분 뒤 결과, 목록, 상세 화면에 "처리가 중단되었습니다. 음성 파일을 다시 올려 주세요"가 보인다. (Task 3 `isStalled` 테스트, Task 8 결과 화면 테스트)
2. **Gemini가 깨진 JSON이나 빈 안건을 돌려줌**: `failed`와 "AI 정리 결과를 읽지 못했습니다"를 남기고, 원문(rawText)은 보존한다. (Task 6, Task 7 테스트)
3. **Gemini 한도 초과(429)나 일시 오류**: 조각 하나가 실패하면 5초 뒤 한 번 다시 시도하고, 그래도 실패하면 "AI 사용 한도를 넘었습니다. 잠시 후 다시 시도해 주세요"로 `failed`가 된다. (Task 7 테스트)
4. **이메일 대소문자 차이**: 허용 목록에 있으면 통과한다. (Task 1 규칙 테스트)
5. **회의 삭제 후 할 일**: 하위 `agendaItems`까지 지워 할 일 페이지에 남지 않는다. (Task 4 테스트)

---

### Task 0: 프로젝트 골격

**Files:**
- Create: `firebase.json`, `.firebaserc`, `firestore.rules`, `firestore.indexes.json`, `lib/firebase_options.dart`, `rules-test/package.json`
- Modify: `pubspec.yaml`, `.gitignore`, `lib/main.dart`
- Delete: `wrangler.toml`, `web/_redirects`

- [ ] **Step 1:** `firebase firestore:databases:create "(default)" --location=asia-northeast3 --project meetdocs-team-1212`를 실행한다. Expected: 생성 성공.
- [ ] **Step 2:** `firebase.json`과 `.firebaserc`를 작성한다. 내용은 firestore(rules, indexes), hosting(`build/web`, `** → /index.html` rewrite), emulators(auth 9099, firestore 8080, ui 꺼짐)다. `.gitignore`에 `rules-test/node_modules`, `.firebase/`, `firebase-debug.log`를 추가한다.
- [ ] **Step 3:** FlutterFire CLI를 설치하고 `flutterfire configure --project=meetdocs-team-1212 --platforms=web --yes`를 실행해 `lib/firebase_options.dart`를 만든다.
- [ ] **Step 4:** `pubspec.yaml`에 Tech Stack의 패키지를 추가하고 `dio`, `http_parser`를 제거한다. dev 의존성에는 fake_cloud_firestore와 firebase_auth_mocks를 넣는다. `main.dart`는 `Firebase.initializeApp`을 호출한다. `--dart-define=USE_EMULATORS=true`이면 auth와 firestore를 에뮬레이터로 연결한다.
- [ ] **Step 5:** `wrangler.toml`과 `web/_redirects`를 지운다. Expected: `flutter pub get` 성공.
- [ ] **Step 6:** 커밋 "chore: firebase spark scaffold".

### Task 1: Firestore 보안 규칙

**Files:** Modify `firestore.rules`. Create `rules-test/rules.test.ts`.

- [ ] **Step 1: 실패하는 테스트 작성** (시드: `config/team.emails = ['member@example.com']`)
  - `비로그인 사용자는 meetings 읽기 거부`
  - `비팀원(other@example.com)은 meetings, templates 읽기·쓰기 거부`
  - `팀원은 meetings, agendaItems, templates 읽기·쓰기 허용`
  - `토큰 이메일이 Member@Example.com이어도 허용`
  - `팀원도 config/team 쓰기 거부, 읽기는 허용`
  - `비팀원은 config/team 읽기 거부`
  - `collectionGroup('agendaItems') 쿼리는 팀원만 허용`
- [ ] **Step 2:** `cd rules-test && npm i && npx firebase emulators:exec --only firestore --project demo-meetdocs "npx vitest run"`를 실행한다. Expected: 기본 규칙(전부 거부)에서는 팀원 허용 테스트가 FAIL.
- [ ] **Step 3:** 규칙을 구현한다. `isTeam()`은 `request.auth != null && request.auth.token.email.lower() in get(/databases/$(database)/documents/config/team).data.emails`로 만들고, 컬렉션 그룹 규칙은 `match /{path=**}/agendaItems/{id}`로 둔다.
- [ ] **Step 4:** 같은 명령을 실행해 Expected: PASS를 확인한다.
- [ ] **Step 5:** 커밋 "feat: team-only firestore rules".

### Task 2: 로그인과 팀 접근 제어

**Files:**
- Create: `lib/core/firebase/firebase_providers.dart`, `lib/features/auth/data/auth_repository.dart`, `lib/features/auth/provider/auth_provider.dart`, `lib/features/auth/view/login_screen.dart`, `lib/core/router/auth_redirect.dart`
- Modify: `lib/core/router/app_router.dart`, `lib/shared/widgets/sidebar.dart`(로그아웃 버튼)
- Test: `test/core/router/auth_redirect_test.dart`

**Interfaces — Produces:**
- `firestoreProvider`, `firebaseAuthProvider`, `currentUserEmailProvider (String?)`
- `enum AuthStatus { loading, signedOut, notTeamMember, teamMember }`
- `authStatusProvider: StreamProvider<AuthStatus>`. `config/team`을 읽다가 permission-denied가 나면 `notTeamMember`로 본다.
- `String? authRedirect(AuthStatus status, String location)`
- `AuthRepository { Future<void> signInWithGoogle(); Future<void> signOut(); }`. 웹에서는 `signInWithPopup`을 쓴다.
- `/login` 화면: 로그인 버튼. notTeamMember이면 "접근 권한이 없습니다. 팀 관리자에게 이메일 등록을 요청하세요"와 "다른 계정으로 로그인" 버튼을 보여 준다.

- [ ] **Step 1: 실패하는 테스트 작성**
  - `signedOut, /history → /login`
  - `notTeamMember, / → /login`
  - `teamMember, /login → /`
  - `teamMember, /detail/abc → null`
  - `loading → null`
- [ ] **Step 2:** `flutter test test/core/router/auth_redirect_test.dart` → Expected: FAIL
- [ ] **Step 3:** 구현한다. GoRouter에 `redirect`와 `refreshListenable`을 연결한다.
- [ ] **Step 4:** 같은 명령 → Expected: PASS
- [ ] **Step 5:** 커밋 "feat: google sign-in with team allowlist".

### Task 3: 모델을 Firestore 기준으로 변경

**Files:**
- Modify: `lib/features/meeting/model/meeting_model.dart`, `lib/features/template/model/template_model.dart`
- Create: `lib/features/todo/model/todo_entry.dart`
- Test: `test/features/meeting/meeting_model_test.dart`(재작성), `test/features/meeting/fixed_meeting_minutes_test.dart`(ID 타입 수정)

**Interfaces — Produces:**
- `enum MeetingStatus { transcribing, analyzing, completed, failed }`. 모르는 값은 `failed`로 본다.
- `Meeting { String id; String title; MeetingStatus status; ({int done, int total})? progress; String? error; String? templateId; List<String> sectionTitles; String audioFileName; int? durationSec; String? rawText; String? participants; DateTime createdAt; DateTime? updatedAt; List<AgendaItem> agendaItems; bool isStalled(DateTime now); }`
  - `Meeting.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc, {List<AgendaItem> agendaItems = const []})`
  - 기존 `statusLabel`은 없애고 `status`로 합친다. `minutesSections`는 `sectionTitles`로 이름을 바꾼다. `formattedDate`, `copyWith`는 유지한다.
- `AgendaItem { String id; ...기존 필드 }`, `AgendaItem.fromFirestore(doc)`, `Map<String, dynamic> toFirestore()`
- `Template { String id; String name; String? description; List<String> agendaItems; List<String> participants; DateTime? createdAt; }`, `Template.fromFirestore(doc)`
- `TodoEntry { String meetingId; String meetingTitle; DateTime meetingCreatedAt; String agendaItemId; String agenda; int index; String text; bool checked; }`
- `AudioFile` 클래스는 삭제한다.

- [ ] **Step 1: 실패하는 테스트 작성**
  - `fromFirestore: status 문자열 매핑, 모르는 값은 failed`
  - `fromFirestore: createdAt이 null(서버 시간 대기 중)이면 DateTime.now() 근처`
  - `isStalled: transcribing이고 updatedAt이 11분 전이면 true, 9분 전이면 false, completed이면 항상 false`
  - `AgendaItem: actionChecked가 짧아도 isActionChecked(범위 밖) == false`
  - `AgendaItem: toFirestore → fromFirestore 왕복 시 필드 보존`
  - 기존 fixed_meeting_minutes 테스트가 ID 타입만 바뀐 채로 통과한다.
- [ ] **Step 2:** `flutter test test/features/meeting` → Expected: FAIL
- [ ] **Step 3:** 구현한다. `fromJson`은 삭제한다.
- [ ] **Step 4:** 같은 명령 → Expected: PASS
- [ ] **Step 5:** 커밋 "refactor: firestore-backed models".

### Task 4: 저장소 계층

**Files:**
- Create: `lib/features/meeting/data/meeting_repository.dart`, `lib/features/template/data/template_repository.dart`, `lib/features/todo/data/todo_repository.dart`
- Test: `test/features/meeting/meeting_repository_test.dart`, `test/features/template/template_repository_test.dart`, `test/features/todo/todo_repository_test.dart`

**Interfaces — Consumes:** Task 3 모델. **Produces** (생성자는 `FirebaseFirestore`와 `String? Function() currentEmail`을 주입받는다):
- `MeetingRepository`
  - `Stream<List<Meeting>> watchAll()`: createdAt 내림차순
  - `Stream<Meeting> watch(String id)`: 문서와 agendaItems(order 순)를 합침
  - `Future<String> create({required String title, required String audioFileName, String? templateId, required List<String> sectionTitles})`: status=transcribing, updatedAt=serverTimestamp
  - `Future<void> updateProgress(String id, {required int done, required int total})`
  - `Future<void> saveTranscript(String id, String rawText, {int? durationSec})`: status=analyzing로 바꿈
  - `Future<void> setAnalyzing(String id)`
  - `Future<void> saveAgenda(String id, List<AgendaItem> items)`: 기존 agendaItems를 지우고 새로 쓴 뒤 status=completed, error 삭제(batch 1회)
  - `Future<void> markFailed(String id, String message)`
  - `Future<void> updateRawText(String id, String rawText)`
  - `Future<void> rename(String id, String title)`
  - `Future<void> delete(String id)`: agendaItems까지 batch로 삭제
  - `Future<void> setActionChecked(String meetingId, String itemId, int index, bool checked)`
  - `Future<void> deleteActionItem(String meetingId, String itemId, int index)`: 트랜잭션으로 처리하고, 지우기 전에 actionChecked 길이를 actionItems에 맞춤
  - 모든 쓰기에 `updatedAt: FieldValue.serverTimestamp()`를 넣는다.
- `TemplateRepository`: `Stream<List<Template>> watchAll()`, `Future<String> create({required String name, String? description, required List<String> agendaItems, required List<String> participants})`, `Future<void> delete(String id)`
- `TodoRepository`: `Stream<List<TodoEntry>> watchAll()`. collectionGroup('agendaItems')를 meetings와 합쳐 할 일 하나당 항목 하나를 만든다. 상위 meeting이 없으면 버린다. 정렬은 meetingCreatedAt 내림차순이다.

- [ ] **Step 1: 실패하는 테스트 작성** (fake_cloud_firestore)
  - `delete: agendaItems 하위 문서까지 삭제`
  - `deleteActionItem: actionChecked가 짧아도 같은 index가 지워지고 두 배열 길이가 같다`
  - `saveAgenda: 기존 안건을 교체하고 status=completed, error 필드 없음`
  - `watch: agendaItems가 order 순`
  - `create: status=transcribing, sectionTitles와 templateId 저장`
  - `TodoRepository.watchAll: 회의 두 개의 할 일이 펼쳐지고 checked가 반영되며, 부모가 없는 항목은 제외`
  - `TemplateRepository.create: participants를 리스트로 저장`
- [ ] **Step 2:** `flutter test test/features` → Expected: 새 테스트 FAIL
- [ ] **Step 3:** 구현한다.
- [ ] **Step 4:** 같은 명령 → Expected: PASS
- [ ] **Step 5:** 커밋 "feat: firestore repositories".

### Task 5: 음성 준비(조각내기)

**Files:**
- Create: `lib/features/processing/audio/wav_encoder.dart`, `lib/features/processing/audio/chunk_plan.dart`, `lib/features/processing/audio/audio_preparer.dart`, `lib/features/processing/audio/web_audio_preparer.dart`
- Test: `test/features/processing/wav_encoder_test.dart`, `test/features/processing/chunk_plan_test.dart`

**Interfaces — Produces:**
- `Uint8List encodeWav16(Float32List monoSamples, int sampleRate)`: PCM 16bit, 범위 밖 샘플은 클램프
- `List<(int start, int end)> chunkRanges(int totalSamples, int sampleRate, {int chunkSeconds = 300})`
- `class AudioChunk { final Uint8List bytes; final String mimeType; }`
- `class PreparedAudio { final List<AudioChunk> chunks; final int? durationSec; }`
- `abstract class AudioPreparer { Future<PreparedAudio> prepare(Uint8List bytes, String fileName); }`
- `class AudioTooLongException implements Exception`. 메시지는 "2시간 이하의 음성만 처리할 수 있습니다"다.
- `WebAudioPreparer implements AudioPreparer`
  - 18MB 이하면 원본 한 조각을 쓰고, mimeType은 확장자로 정한다(mp3→audio/mpeg, m4a→audio/mp4, wav→audio/wav, webm→audio/webm, ogg/opus→audio/ogg, aac→audio/aac, mp4→video/mp4).
  - 18MB를 넘으면 `package:web`의 `OfflineAudioContext`/`AudioContext.decodeAudioData`로 디코딩한다. 채널 평균으로 모노를 만들고 16000Hz로 리샘플한 뒤 `chunkRanges`와 `encodeWav16`으로 `audio/wav` 조각을 만든다. 7200초를 넘으면 `AudioTooLongException`을 던진다.

- [ ] **Step 1: 실패하는 테스트 작성**
  - `encodeWav16: 헤더가 'RIFF'…'WAVE'이고, fmt의 채널=1, sampleRate=16000, bitsPerSample=16, data 크기 = 샘플수*2`
  - `encodeWav16: 1.5 → 32767, -1.5 → -32768`
  - `chunkRanges: 16000Hz, 700초 → [(0,4.8M),(4.8M,9.6M),(9.6M,11.2M)]`
  - `chunkRanges: 0 샘플 → 빈 리스트`
- [ ] **Step 2:** `flutter test test/features/processing` → Expected: FAIL
- [ ] **Step 3:** 구현한다. `WebAudioPreparer`는 단위 테스트 대상이 아니다. Task 10의 실제 파일 확인으로 검증한다.
- [ ] **Step 4:** 같은 명령 → Expected: PASS
- [ ] **Step 5:** 커밋 "feat: browser audio chunking".

### Task 6: AI 모듈(프롬프트, 결과 검증, Firebase AI Logic 클라이언트)

**Files:**
- Create: `lib/features/processing/ai/agenda_parser.dart`, `lib/features/processing/ai/prompts.dart`, `lib/features/processing/ai/ai_client.dart`, `lib/features/processing/ai/firebase_ai_client.dart`
- Test: `test/features/processing/agenda_parser_test.dart`, `test/features/processing/prompts_test.dart`

**Interfaces — Produces:**
- `class UserFacingException implements Exception { final String message; }`
- `List<AgendaItem> parseAgenda(String raw)`: id는 빈 문자열이고 order는 배열 순서다. 실패하거나 결과가 비면 `UserFacingException('AI 정리 결과를 읽지 못했습니다')`를 던진다.
- `String transcribePrompt({String? previousTail})`, `String analyzePrompt(String rawText, List<String> sectionTitles)`
- `abstract class AiClient { Future<String> transcribe(AudioChunk chunk, {String? previousTail}); Future<String> analyzeRaw(String rawText, List<String> sectionTitles); }`
- `FirebaseAiClient implements AiClient`. `FirebaseAI.googleAI().generativeModel(model: geminiModel, generationConfig: ...)`를 쓰고, analyze는 `responseMimeType: 'application/json'`과 `responseSchema`로 요청한다. 429(`QuotaExceeded` 계열) 오류는 `RateLimitException`으로 바꿔 던진다.
- `class RateLimitException implements Exception`

- [ ] **Step 1: 실패하는 테스트 작성**
  - `parseAgenda: 정상 JSON을 읽고 actionChecked를 actionItems 길이만큼 false로 채운다`
  - `parseAgenda: \`\`\`json 펜스로 감싼 응답도 읽는다`
  - `parseAgenda: 깨진 JSON → UserFacingException('AI 정리 결과를 읽지 못했습니다')`
  - `parseAgenda: 빈 배열 → UserFacingException`
  - `parseAgenda: 문자열 배열 필드에 null이나 숫자가 섞이면 null은 버리고 숫자는 문자열로`
  - `analyzePrompt: sectionTitles가 비면 '회의 안건', '안건 1', '안건 2', '안건 3', '기타'를 포함하고, 있으면 그 제목들이 입력 순서대로 나온다`
  - `transcribePrompt: previousTail이 있으면 그 텍스트가 포함된다`
- [ ] **Step 2:** `flutter test test/features/processing` → Expected: FAIL
- [ ] **Step 3:** 구현한다.
- [ ] **Step 4:** 같은 명령 → Expected: PASS
- [ ] **Step 5:** 커밋 "feat: gemini prompts and agenda parsing via firebase ai logic".

### Task 7: 처리 파이프라인(MeetingProcessor)

**Files:**
- Create: `lib/features/processing/meeting_processor.dart`, `lib/features/processing/processing_provider.dart`, `lib/core/utils/leave_guard.dart`
- Test: `test/features/processing/meeting_processor_test.dart`

**Interfaces — Consumes:** Task 4 `MeetingRepository`, Task 5 `AudioPreparer`/`PreparedAudio`, Task 6 `AiClient`/`parseAgenda`/예외들. **Produces:**
- `class MeetingProcessor { MeetingProcessor(MeetingRepository repo, AudioPreparer preparer, AiClient ai, {Duration retryDelay = const Duration(seconds: 5)}); Future<void> processAudio(String meetingId, Uint8List bytes, String fileName, List<String> sectionTitles); Future<void> reanalyze(String meetingId, String rawText, List<String> sectionTitles); }`
  - 처리하는 동안 예외를 밖으로 던지지 않는다. 실패는 `repo.markFailed`로 남긴다.
  - 문구는 `UserFacingException`, `AudioTooLongException`이면 그 메시지, `RateLimitException`이면 "AI 사용 한도를 넘었습니다. 잠시 후 다시 시도해 주세요", 그 밖에는 "처리 중 오류가 발생했습니다. 다시 시도해 주세요"다.
  - 조각 하나가 실패하면 `retryDelay` 뒤 한 번만 다시 시도한다.
- `processingProvider`: `NotifierProvider<ProcessingNotifier, Set<String>>`(처리 중인 meetingId 집합). `start(...)`, `reanalyze(...)`. 집합이 비어 있지 않으면 `leave_guard`로 `beforeunload` 경고를 켠다.
- `void setLeaveGuard(bool enabled)`: `package:web`의 `window.onbeforeunload`

- [ ] **Step 1: 실패하는 테스트 작성** (fake_cloud_firestore와 가짜 AudioPreparer/AiClient, retryDelay=Duration.zero)
  - `processAudio: 조각 3개 → progress가 1/3, 2/3, 3/3으로 갱신되고 rawText는 세 결과를 줄바꿈으로 이은 값, 최종 completed와 agendaItems 저장`
  - `processAudio: 두 번째 조각 transcribe 호출 시 previousTail = 첫 결과의 마지막 500자`
  - `processAudio: 한 조각이 한 번 실패한 뒤 성공하면 completed`
  - `processAudio: RateLimitException이 두 번 연속이면 failed, error='AI 사용 한도를 넘었습니다. 잠시 후 다시 시도해 주세요'`
  - `processAudio: parseAgenda 실패 → failed이고 rawText는 저장되어 있음`
  - `processAudio: AudioTooLongException → failed, error='2시간 이하의 음성만 처리할 수 있습니다'`
  - `reanalyze: transcribe를 호출하지 않고 rawText 갱신 후 agendaItems 교체`
- [ ] **Step 2:** `flutter test test/features/processing/meeting_processor_test.dart` → Expected: FAIL
- [ ] **Step 3:** 구현한다.
- [ ] **Step 4:** 같은 명령 → Expected: PASS
- [ ] **Step 5:** 커밋 "feat: in-browser meeting processing pipeline".

### Task 8: 화면 연결, 옛 코드와 음성 기능 제거

**Files:**
- Modify: `lib/features/meeting/provider/meeting_provider.dart`, `lib/features/template/provider/template_provider.dart`, `lib/core/router/app_router.dart`, `lib/features/home/view/home_screen.dart`, `lib/features/meeting/view/result_screen.dart`, `lib/features/meeting/view/detail_screen.dart`, `lib/features/meeting/view/transcript_screen.dart`, `lib/features/meeting/meeting_actions.dart`, `lib/features/history/view/history_screen.dart`, `lib/features/todo/view/todo_screen.dart`, `lib/features/template/view/template_screen.dart`, `lib/shared/widgets/status_badge.dart`, `lib/shared/widgets/sidebar.dart`, `lib/shared/widgets/upload_title_dialog.dart`, `lib/core/network/error_message.dart`, `test/shared/widgets/*`, `test/core/network/error_message_test.dart`
- Delete: `lib/core/network/dio_client.dart`, `lib/core/network/poll.dart`, `lib/core/constants/api_constants.dart`, `lib/features/meeting/provider/processing_provider.dart`, `lib/features/audio/`(전부), `test/core/network/poll_test.dart`
- Test: `test/features/meeting/result_screen_test.dart`

**Interfaces — Produces:** `meetingRepositoryProvider`, `templateRepositoryProvider`, `todoRepositoryProvider`, `meetingsProvider: StreamProvider<List<Meeting>>`, `meetingDetailProvider: StreamProvider.family<Meeting, String>`, `templatesProvider`, `todosProvider: StreamProvider<List<TodoEntry>>`. 라우트 `:meetingId`, `?template=`는 String이고 `/audio` 라우트는 삭제한다.

- [ ] **Step 1: 실패하는 테스트 작성**
  - `ResultScreen: transcribing + progress(2/5) → '음성 변환 중 (2/5)'`
  - `ResultScreen: analyzing → 'AI 정리 중'`
  - `ResultScreen: completed → '회의록 보기' 버튼`
  - `ResultScreen: failed → error 문구`
  - `ResultScreen: transcribing, updatedAt 11분 전, 이 탭에서 처리 중이 아님 → '처리가 중단되었습니다. 음성 파일을 다시 올려 주세요'`
  - `friendlyError: FirebaseException(permission-denied) → '접근 권한이 없습니다'`
- [ ] **Step 2:** `flutter test` → Expected: 새 테스트 FAIL
- [ ] **Step 3:** 구현한다.
  - provider를 스트림으로 바꾸고, 낙관적 업데이트와 `ref.invalidate` 새로고침 코드를 지운다.
  - 홈: 파일을 검증(150MB, 확장자)한다. 제목 대화상자에서는 음성 이름 입력란을 없앤다. `repo.create`를 호출한 뒤 `processingProvider.start`를 부르고 `/result/:id`로 이동한다. 최근 음성 섹션은 삭제한다.
  - 사이드바: "음성 기록" 메뉴를 삭제한다.
  - 상세: 재분석은 `processingProvider.reanalyze`로 한다. 저장 섹션은 미리보기, Markdown, PDF, DOCX만 남긴다(PDF와 DOCX는 Task 9에서 연결하고, 이 단계에서는 버튼 자리만 남긴다).
  - 할 일: `List<TodoEntry>`를 meetingId별로 묶어 기존 화면 구조로 보여 준다.
  - 상태 배지 문구: 변환 중 / 정리 중 / 완료 / 실패 / 중단됨(`isStalled`)
- [ ] **Step 4:** `flutter analyze` → Expected: 오류 0, 경고 0. `flutter test` → Expected: 전부 PASS. `grep -rn "dio\|ApiConstants\|hf.space\|AudioFile" lib` → Expected: 결과 없음.
- [ ] **Step 5:** 커밋 "refactor: wire screens to firebase, drop HF backend and audio features".

### Task 9: PDF와 DOCX 내보내기

**Files:** Create `lib/features/meeting/export/minutes_exporter.dart`. Modify `lib/features/meeting/view/detail_screen.dart`. Test `test/features/meeting/minutes_exporter_test.dart`.

**Interfaces — Produces:** `class MinutesExporter { static String toMarkdown(Meeting m); static Future<Uint8List> toPdf(Meeting m); static Uint8List toDocx(Meeting m); static String fileName(Meeting m, String ext); }`. `fileName`은 `\/:*?"<>|`를 `_`로 바꾼다. 기존 detail_screen의 Markdown 생성 코드는 `toMarkdown`으로 옮긴다.

- [ ] **Step 1: 실패하는 테스트 작성** (안건 2개, 결정, 할 일이 있는 예시 Meeting)
  - `toMarkdown: 옮기기 전 detail_screen 출력과 같다` (옮기기 전에 출력을 기준값으로 고정)
  - `toPdf: '%PDF'로 시작` (`fonts/NanumGothic.ttf` 로드)
  - `toDocx: zip의 word/document.xml에 제목, 섹션 제목, 할 일 텍스트가 있고 &와 <가 이스케이프됨`
  - `fileName: 'a/b:c' → 'a_b_c.pdf'`
- [ ] **Step 2:** `flutter test test/features/meeting/minutes_exporter_test.dart` → Expected: FAIL
- [ ] **Step 3:** 구현한다(DOCX는 `archive`로 최소 OOXML 4개 파일). 상세 화면 버튼에 연결해 `downloadBytes`로 내려받게 한다.
- [ ] **Step 4:** 같은 명령 → Expected: PASS
- [ ] **Step 5:** 커밋 "feat: client-side pdf and docx export".

### Task 10: 콘솔 설정, 배포, 실제 동작 확인

**Files:** Modify `README.md`(콘솔 설정, `config/team` 등록, 에뮬레이터 실행, 배포 방법), `DESIGN.md`(Implementation constraints와 음성 기록 메뉴 제거 반영), `lib/main.dart`(App Check 활성화: `ReCaptchaV3Provider(String.fromEnvironment('RECAPTCHA_SITE_KEY'))`)

- [ ] **Step 1:** 사용자가 콘솔에서 할 일
  - Authentication → Google 사용 설정
  - AI Logic → Gemini Developer API로 시작
  - App Check → 웹 앱에 reCAPTCHA v3 등록(사이트 키를 받아 둠)
  - Firestore에 `config/team {emails: [...소문자]}` 문서 생성
- [ ] **Step 2:** `flutter build web --release --dart-define=RECAPTCHA_SITE_KEY=<사이트 키>`를 실행하고 `firebase deploy --only firestore,hosting`을 실행한다. Expected: Hosting URL 출력.
- [ ] **Step 3: 실제 동작 확인** (Hosting URL에서)
  1. 팀원 로그인 → 홈. 비팀원 → "접근 권한이 없습니다".
  2. 2분짜리 음성(18MB 이하) → 변환 → 정리 → 완료, 상세 화면에 안건이 나온다.
  3. 30~60분짜리 음성(18MB 초과) → 진행 표시가 조각 수만큼 오르고 완료된다. 브라우저가 멈추지 않는다.
  4. 처리 중 탭 닫기 시도 → 경고가 뜬다. 강제로 닫고 10분 뒤 다시 열면 "처리가 중단되었습니다".
  5. 원문 수정 후 재분석 → 안건이 바뀐다.
  6. 할 일 체크와 삭제가 할 일 페이지와 상세 화면 양쪽에 반영된다. 회의를 삭제하면 할 일에서도 사라진다.
  7. Markdown, PDF, DOCX 다운로드에서 한글이 정상으로 나온다.
- [ ] **Step 4:** 커밋 "docs: firebase spark setup and deploy guide".
