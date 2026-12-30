import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ming_store/core/download/hash_verifier.dart';
import 'package:ming_store/core/error/app_exception.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('ming_store_hash_test');
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<String> writeFile(String name, List<int> bytes) async {
    final file = File('${tempDir.path}/$name');
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }

  group('sha256OfFile', () {
    test('空文件的摘要与 crypto 直接计算一致', () async {
      final path = await writeFile('empty.bin', const []);
      expect(await sha256OfFile(path), sha256OfBytes(const []));
      expect(await sha256OfFile(path), 'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855');
    });

    test('小文件摘要正确', () async {
      final path = await writeFile('hello.txt', 'hello ming-store'.codeUnits);
      expect(await sha256OfFile(path), sha256OfBytes('hello ming-store'.codeUnits));
    });

    test('跨多个分块的大文件摘要正确', () async {
      // 约 1.5MB，跨越多个 64KB 分块，且长度不是分块的整数倍
      final bytes = List<int>.generate(1024 * 1024 + 3 * hashChunkSize + 12345, (i) => i % 251);
      final path = await writeFile('big.bin', bytes);
      expect(await sha256OfFile(path), sha256OfBytes(bytes));
    });

    test('文件不存在时抛出 FileSystemException', () async {
      await expectLater(
        sha256OfFile('${tempDir.path}/missing.bin'),
        throwsA(isA<FileSystemException>()),
      );
    });
  });

  group('verifyFile', () {
    test('摘要一致时返回 true', () async {
      final path = await writeFile('ok.txt', 'abc'.codeUnits);
      expect(await verifyFile(path, sha256OfBytes('abc'.codeUnits)), isTrue);
    });

    test('摘要不区分大小写与首尾空白', () async {
      final path = await writeFile('ok.txt', 'abc'.codeUnits);
      expect(
        await verifyFile(path, '  ${sha256OfBytes('abc'.codeUnits).toUpperCase()} '),
        isTrue,
      );
    });

    test('摘要不一致时抛出 HashMismatchException', () async {
      final path = await writeFile('bad.txt', 'abc'.codeUnits);
      const expected = '0000000000000000000000000000000000000000000000000000000000000000';
      await expectLater(
        verifyFile(path, expected),
        throwsA(
          isA<HashMismatchException>()
              .having((e) => e.expected, 'expected', expected)
              .having(
                (e) => e.actual,
                'actual',
                sha256OfBytes('abc'.codeUnits),
              )
              .having((e) => e.userMessage, 'userMessage', contains('SHA-256')),
        ),
      );
    });
  });

  test('hashEquals 与 shortSha256', () {
    expect(hashEquals('ABC', ' abc '), isTrue);
    expect(hashEquals('ABC', 'abd'), isFalse);
    expect(shortSha256('abcdefabcdefabcdef', 12), 'abcdefabcdef');
    expect(shortSha256('abc'), 'abc');
  });
}
