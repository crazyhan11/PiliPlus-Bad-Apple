import 'package:PiliPlus/models/common/video/cdn_type.dart';
import 'package:PiliPlus/utils/video_utils.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const cosov =
      'https://upos-sz-mirrorcosov.bilivideo.com/upgcxcode/01/video.m4s'
      '?os=cosovbv&upsig=cosov-signature';
  const akamai =
      'https://upos-hz-mirrorakam.akamaized.net/upgcxcode/01/video.m4s'
      '?os=akam&upsig=akamai-signature&hdnts=exp%3D123~hmac%3Dabc&x=one%2btwo';

  setUp(() {
    VideoUtils.cdnService = CDNService.akamai;
    VideoUtils.disableAudioCDN = false;
  });

  test('Akamai keeps API-provided signed URL byte-for-byte', () {
    expect(VideoUtils.getCdnUrl([cosov, akamai]), akamai);
    expect(VideoUtils.getCdnUrl([akamai, cosov]), akamai);
  });

  test('Akamai missing backup falls back to primary without rewriting', () {
    expect(VideoUtils.getCdnUrl([cosov]), cosov);
  });

  test('Akamai audio honors disabled audio CDN', () {
    VideoUtils.disableAudioCDN = true;
    expect(VideoUtils.getCdnUrl([cosov, akamai], isAudio: true), cosov);
    expect(VideoUtils.getCdnUrl([cosov, akamai]), akamai);
  });

  test('other CDN host replacements force HTTPS port 443', () {
    final result = VideoUtils.getCdnUrl(
      [cosov],
      defaultCDNService: CDNService.ali,
    );
    expect(Uri.parse(result).port, 443);
  });
}
