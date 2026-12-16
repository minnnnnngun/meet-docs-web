// v2 (2026-12-16): 새 파일. 브라우저(WebCodecs)가 만든 Opus 패킷을 Ogg 파일로 묶는다.
// 16kHz 모노 WAV(초당 32KB) 대신 Opus(초당 약 3KB)로 보내 업로드량을 약 10분의 1로 줄인다.
import 'dart:convert';
import 'dart:typed_data';

/// Ogg 페이지 CRC(다항식 0x04C11DB7, 반사 없음, 초기값 0).
final Uint32List _crcTable = () {
  final t = Uint32List(256);
  for (var i = 0; i < 256; i++) {
    var r = (i << 24) & 0xffffffff;
    for (var j = 0; j < 8; j++) {
      r = (r & 0x80000000) != 0
          ? ((r << 1) ^ 0x04c11db7) & 0xffffffff
          : (r << 1) & 0xffffffff;
    }
    t[i] = r;
  }
  return t;
}();

int oggCrc32(Uint8List bytes) {
  var crc = 0;
  for (final b in bytes) {
    crc =
        (((crc << 8) & 0xffffffff) ^ _crcTable[((crc >> 24) ^ b) & 0xff]) &
        0xffffffff;
  }
  return crc;
}

/// Opus 기본 지연(48kHz 기준 표본 수). 인코더가 알려 주지 않을 때 쓴다.
const defaultOpusPreSkip = 312;

/// 한 페이지에 넣는 최대 패킷 수(20ms 패킷이면 1초).
const _packetsPerPage = 50;
const _serial = 0x4d444f43; // 'MDOC'

/// [packets]: Opus 패킷, [durations48k]: 패킷마다 48kHz 기준 표본 수(보통 960).
/// [totalSamples]: 원래 입력 표본 수([inputSampleRate] 기준). 마지막 페이지의
/// 위치를 여기에 맞춰 인코더가 덧붙인 끝부분 여백을 잘라낸다.
Uint8List muxOggOpus(
  List<Uint8List> packets,
  List<int> durations48k, {
  required int inputSampleRate,
  required int totalSamples,
  int preSkip = defaultOpusPreSkip,
}) {
  if (packets.isEmpty || packets.length != durations48k.length) {
    throw ArgumentError('패킷과 길이 목록이 맞지 않습니다');
  }

  final head = Uint8List(19);
  final hv = ByteData.sublistView(head);
  head.setAll(0, ascii.encode('OpusHead'));
  head[8] = 1; // 버전
  head[9] = 1; // 채널 수(모노)
  hv.setUint16(10, preSkip, Endian.little);
  hv.setUint32(12, inputSampleRate, Endian.little);
  hv.setInt16(16, 0, Endian.little); // 출력 이득
  head[18] = 0; // 채널 매핑

  final vendor = ascii.encode('MeetDocs');
  final tags = Uint8List(8 + 4 + vendor.length + 4);
  final tv = ByteData.sublistView(tags);
  tags.setAll(0, ascii.encode('OpusTags'));
  tv.setUint32(8, vendor.length, Endian.little);
  tags.setAll(12, vendor);
  tv.setUint32(12 + vendor.length, 0, Endian.little); // 주석 0개

  final pages = <Uint8List>[
    _page([head], 0, 0, 0x02), // 첫 페이지(BOS)
    _page([tags], 0, 1, 0),
  ];

  final endGranule = preSkip + (totalSamples * 48000 / inputSampleRate).round();
  var seq = 2;
  var granule = preSkip;
  var current = <Uint8List>[];
  var segments = 0;
  for (var i = 0; i < packets.length; i++) {
    final p = packets[i];
    final need = p.length ~/ 255 + 1;
    if (current.isNotEmpty &&
        (segments + need > 255 || current.length >= _packetsPerPage)) {
      pages.add(
        _page(current, granule < endGranule ? granule : endGranule, seq++, 0),
      );
      current = <Uint8List>[];
      segments = 0;
    }
    current.add(p);
    segments += need;
    granule += durations48k[i];
  }
  pages.add(_page(current, endGranule, seq++, 0x04)); // 마지막 페이지(EOS)

  final out = BytesBuilder(copy: false);
  for (final p in pages) {
    out.add(p);
  }
  return out.takeBytes();
}

Uint8List _page(List<Uint8List> packets, int granule, int seq, int flags) {
  final lacing = <int>[];
  var bodyLength = 0;
  for (final p in packets) {
    var n = p.length;
    bodyLength += n;
    while (n >= 255) {
      lacing.add(255);
      n -= 255;
    }
    lacing.add(n);
  }
  final out = Uint8List(27 + lacing.length + bodyLength);
  final v = ByteData.sublistView(out);
  out.setAll(0, ascii.encode('OggS'));
  out[4] = 0; // 버전
  out[5] = flags;
  // 64비트 위치를 32비트 두 개로 쓴다(웹(dart2js)은 setInt64를 지원하지 않는다).
  v.setUint32(6, granule & 0xffffffff, Endian.little);
  v.setUint32(10, granule ~/ 0x100000000, Endian.little);
  v.setUint32(14, _serial, Endian.little);
  v.setUint32(18, seq, Endian.little);
  v.setUint32(22, 0, Endian.little); // CRC 자리(계산할 때는 0)
  out[26] = lacing.length;
  out.setAll(27, lacing);
  var o = 27 + lacing.length;
  for (final p in packets) {
    out.setAll(o, p);
    o += p.length;
  }
  v.setUint32(22, oggCrc32(out), Endian.little);
  return out;
}
