import 'package:flutter_test/flutter_test.dart';
import 'package:ming_store/core/download/release_checksums.dart';
import 'package:ming_store/core/network/github_models.dart';

ReleaseAsset asset(String name, {int size = 100, String? url}) {
  return ReleaseAsset(
    id: name.hashCode,
    name: name,
    size: size,
    downloadUrl: url ?? 'https://github.com/o/r/d/$name',
    contentType: 'text/plain',
    createdAt: null,
    downloadCount: 0,
  );
}

void main() {
  group('parseChecksums', () {
    test('解析 sha256sum 格式（两个空格与二进制标记）', () {
      const text = '''
1111111111111111111111111111111111111111111111111111111111111111  app-arm64-v8a.apk
2222222222222222222222222222222222222222222222222222222222222222 *app-x86_64.apk
./3333333333333333333333333333333333333333333333333333333333333333  lib.so
''';
      final result = parseChecksums(text);
      expect(result, {
        'app-arm64-v8a.apk': '1' * 64,
        'app-x86_64.apk': '2' * 64,
        'lib.so': '3' * 64,
      });
    });

    test('大写十六进制统一转为小写', () {
      final result = parseChecksums(
        'ABCDEF0123456789ABCDEF0123456789ABCDEF0123456789ABCDEF0123456789  a.bin',
      );
      expect(result['a.bin'], 'abcdef0123456789abcdef0123456789abcdef0123456789abcdef0123456789');
    });

    test('文件名开头的 ./ 会被去掉', () {
      expect(parseChecksums('${'1' * 64}  ./dist/a.apk'), {'dist/a.apk': '1' * 64});
    });

    test('忽略空行、注释与格式不符的行', () {
      const text = '''
# SHA256SUMS
not-a-hash  file.apk
1234  short.apk

1111111111111111111111111111111111111111111111111111111111111111
2222222222222222222222222222222222222222222222222222222222222222 *ok.apk
''';
      expect(parseChecksums(text), {'ok.apk': '2' * 64});
    });

    test('同一文件出现多次时以最后一条为准', () {
      const text =
          '1111111111111111111111111111111111111111111111111111111111111111  a.apk\n'
          '2222222222222222222222222222222222222222222222222222222222222222  a.apk';
      expect(parseChecksums(text), {'a.apk': '2' * 64});
    });

    test('支持 Windows 换行与首尾空白', () {
      const text =
          '  1111111111111111111111111111111111111111111111111111111111111111  a.apk  \r\n';
      expect(parseChecksums(text), {'a.apk': '1' * 64});
    });

    test('空文本返回空表', () {
      expect(parseChecksums(''), isEmpty);
    });
  });

  group('pickChecksumAsset', () {
    test('识别常见校验文件名（不区分大小写）', () {
      for (final name in [
        'checksums.txt',
        'SHA256SUMS',
        'sha256sums.txt',
        'checksum.txt',
        'manifest.sha256',
        'hashes.txt',
        'Checksums',
      ]) {
        expect(pickChecksumAsset([asset(name)])?.name, name, reason: name);
      }
    });

    test('忽略体积超过 1MB 的资产', () {
      expect(pickChecksumAsset([asset('checksums.txt', size: maxChecksumAssetBytes)]), isNull);
      expect(
        pickChecksumAsset([asset('checksums.txt', size: maxChecksumAssetBytes - 1)]),
        isNotNull,
      );
    });

    test('忽略名称匹配但实为二进制的资产', () {
      expect(pickChecksumAsset([asset('checksums.zip')]), isNull);
      expect(pickChecksumAsset([asset('hashes.apk')]), isNull);
    });

    test('忽略没有下载地址的资产', () {
      expect(pickChecksumAsset([asset('checksums.txt', url: '')]), isNull);
    });

    test('没有匹配时返回 null；多个匹配取第一个', () {
      expect(pickChecksumAsset([asset('app.apk'), asset('README.md')]), isNull);
      final picked = pickChecksumAsset([asset('app.apk'), asset('sha256sums'), asset('checksums.txt')]);
      expect(picked?.name, 'sha256sums');
    });
  });
}
