class ApiConstants {
  // 백엔드 주소. AWS(EC2) 배포 시 빌드할 때 주입한다:
  // flutter build web --dart-define=API_BASE_URL=https://<도메인>
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://choiseungwoo-meet-docs.hf.space',
  );
  // 백엔드가 요구하는 공유 비밀키(X-API-Key). 소스에 하드코딩하지 않고 빌드 시 주입한다:
  // flutter build web --dart-define=API_KEY=<HF Spaces Secrets에 등록한 값>
  static const String apiKey = String.fromEnvironment('API_KEY');

  // 음성 파일 업로드 상한(MB). 서버 상한(backend/routers/audio.py MAX_AUDIO_BYTES)과
  // 맞춘다 — 서버는 이보다 큰 원본을 DB에 보관하지 못해 재시작 후 잃어버린다.
  // 서버에 S3를 붙여 상한을 올리면 빌드 시 --dart-define=MAX_UPLOAD_MB=500 으로 맞춘다.
  static const int maxUploadMb = int.fromEnvironment(
    'MAX_UPLOAD_MB',
    defaultValue: 150,
  );

  // meetings
  static const String meetings = '/api/meetings';
  static String meeting(int id) => '/api/meetings/$id';
  static String deleteMeeting(int id) => '/api/meetings/$id';
  static String uploadAudio(int id) => '/api/meetings/$id/upload-audio';
  static String processAudio(int id) => '/api/meetings/$id/process';
  // 변환 진행 상태 폴링 (긴 회의는 백그라운드 변환 → 완료까지 주기적으로 확인)
  static String processStatus(int id) => '/api/meetings/$id/process-status';
  // AI 안건 분석도 백그라운드로 도는 방식 — POST는 즉시 processing만 반환하고
  // 완료 여부는 analyzeStatus를 폴링해서 확인해야 한다(STT와 동일한 패턴).
  static String analyzeMeeting(int id) => '/api/meetings/$id/analyze';
  static String analyzeStatus(int id) => '/api/meetings/$id/analyze-status';
  static String saveMarkdown(int id) => '/api/meetings/$id/save-markdown';
  static String savePlatform(int id, String platform) =>
      '/api/meetings/$id/save-$platform';

  // download (full URL — 새 탭으로 직접 열림. 브라우저 네비게이션은 커스텀 헤더를
  // 못 실으므로 X-API-Key 대신 ?key= 쿼리 파라미터로 인증한다)
  static String get _keyParam => 'key=${Uri.encodeQueryComponent(apiKey)}';
  static String _dl(int id) => '$baseUrl/api/meetings/$id';
  static String downloadPdf(int id) => '${_dl(id)}/download-pdf?$_keyParam';
  static String downloadDocx(int id) => '${_dl(id)}/download-docx?$_keyParam';
  static String downloadMarkdown(int id) =>
      '${_dl(id)}/download-markdown?$_keyParam';
  static String downloadHwpx(int id) => '${_dl(id)}/download-hwpx?$_keyParam';

  // audio
  static const String audioFiles = '/api/audio-files';
  static String deleteAudio(int id) => '/api/audio-files/$id';
  // 고아 음성(회의 삭제됨)을 새 회의로 다시 생성할 때: 새 회의 생성+연결
  static String newMeetingFromAudio(int transcriptId) =>
      '/api/audio-files/$transcriptId/new-meeting';
  // 재생: 브라우저에서 직접 열어 재생(inline)
  static String downloadAudioFile(int id) =>
      '$baseUrl/api/audio-files/$id/download?$_keyParam';
  // 다운로드: attachment 로 받기
  static String downloadAudioFileAttachment(int id) =>
      '$baseUrl/api/audio-files/$id/download?download=true&$_keyParam';

  // templates
  static const String templates = '/api/templates';
  static String template(int id) => '/api/templates/$id';

  // raw text 편집 + 재분석
  static String updateRawText(int id) => '/api/meetings/$id/raw-text';
  // 회의 제목 수정
  static String updateMeetingTitle(int id) => '/api/meetings/$id/title';
  // 음성 이름 수정
  static String updateAudioName(int id) => '/api/audio-files/$id/name';

  // 할 일 모아보기
  static const String todos = '/api/todos';
  // 할 일 체크 토글
  static String toggleActionCheck(int itemId) =>
      '/api/agenda-items/$itemId/action-check';
  // 할 일 삭제 (필요없거나 다 한 항목 정리)
  static String deleteActionItem(int itemId, int index) =>
      '/api/agenda-items/$itemId/action-items/$index';
}
