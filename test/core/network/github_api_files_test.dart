import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ming_store/core/error/app_exception.dart';
import 'package:ming_store/core/network/github_api_impl.dart';
import '../fake_http_adapter.dart';
import '../github_fixtures.dart';

const _downloadUrl = 'https://raw.githubusercontent.com/o/r/main/lib/a.dart';

/// contents API 不带内容、只给下载地址的响应。
Map<String, Object?> _downloadOnly(String url) => <String, Object?>{
  'name': 'a.dart',
  'path': 'lib/a.dart',
  'type': 'file',
  'encoding': 'none',
  'content': '',
  'download_url': url,
};

void main() {
  late FakeHttpAdapter adapter;

  GitHubApiImpl create({String token = '', bool useGhProxy = true}) {
    final client = Dio(GitHubApiImpl.baseOptions());
    client.httpClientAdapter = adapter;
    return GitHubApiImpl(dio: client, token: token, useGhProxy: useGhProxy);
  }

  setUp(() {
    adapter = FakeHttpAdapter.json(const <String, Object?>{});
  });

  group('getReadme', () {
    test('base64 内容（含换行）被正确解码', () async {
      const readme = '# 你好\n\nWorld `code` **bold**\n';
      adapter = FakeHttpAdapter.json(<String, Object?>{
        'name': 'README.md',
        'path': 'README.md',
        'content': wrappedBase64(readme),
        'encoding': 'base64',
      });
      final api = create();
      expect(await api.getReadme(owner: 'o', repo: 'r'), readme);
      expect(adapter.requests.single.path, '/repos/o/r/readme');
      expect(adapter.requests.single.queryParameters, isEmpty);
      await api.getReadme(owner: 'o', repo: 'r', ref: 'dev');
      expect(adapter.requests.last.queryParameters['ref'], 'dev');
    });

    test('不存在（404）→ 该仓库没有 README', () async {
      adapter = FakeHttpAdapter.json(
        const <String, Object?>{'message': 'Not Found'},
        statusCode: 404,
      );
      final exception = await captureAppException(() => create().getReadme(owner: 'o', repo: 'r'));
      expect(exception, isA<ServerException>());
      expect((exception as ServerException).statusCode, 404);
      expect(exception.userMessage, '该仓库没有 README');
    });

    test('base64 非法 → ParseException', () async {
      adapter = FakeHttpAdapter.json(const <String, Object?>{
        'content': '!!!not-base64!!!',
        'encoding': 'base64',
      });
      final exception = await captureAppException(() => create().getReadme(owner: 'o', repo: 'r'));
      expect(exception, isA<ParseException>());
    });

    test('超过 1 MB（无 base64 内容）时回退到 download_url', () async {
      adapter = FakeHttpAdapter.sequence(<FakeHandler>[
        FakeHttpAdapter.json(<String, Object?>{
          'name': 'README.md',
          'type': 'file',
          'content': '',
          'encoding': 'none',
          'download_url': _downloadUrl,
        }),
        FakeHttpAdapter.text('# huge readme\n'),
      ]);
      final api = create(token: 'tok');
      expect(await api.getReadme(owner: 'o', repo: 'r'), '# huge readme\n');
      expect(adapter.requests, hasLength(2));
      expect(adapter.requests.last.uri.toString(), 'https://gh-proxy.com/$_downloadUrl');
      expect(adapter.requests.last.headers['authorization'], isNull);
    });

    test('带 UTF-8 BOM 的 README 会剥离 BOM', () async {
      adapter = FakeHttpAdapter.json(<String, Object?>{
        'content': base64Encode(<int>[0xEF, 0xBB, 0xBF, ...utf8.encode('# 标题\n')]),
        'encoding': 'base64',
      });
      expect(await create().getReadme(owner: 'o', repo: 'r'), '# 标题\n');
    });
  });

  group('readFileText', () {
    test('优先使用 contents API 的 base64 内容', () async {
      adapter = FakeHttpAdapter.json(<String, Object?>{
        ..._downloadOnly(_downloadUrl),
        'content': wrappedBase64('void main() {}\n'),
        'encoding': 'base64',
      });
      final text = await create().readFileText(owner: 'o', repo: 'r', path: 'lib/a.dart');
      expect(text, 'void main() {}\n');
      expect(adapter.requests, hasLength(1));
      expect(adapter.requests.single.path, '/repos/o/r/contents/lib/a.dart');
    });

    test('无 content 时回退到 download_url：经 gh-proxy 且不带令牌', () async {
      adapter = FakeHttpAdapter.sequence(<FakeHandler>[
        FakeHttpAdapter.json(_downloadOnly(_downloadUrl)),
        FakeHttpAdapter.text('class A {}\n'),
      ]);
      final text = await create(token: 'tok').readFileText(
        owner: 'o',
        repo: 'r',
        path: 'lib/a.dart',
        ref: 'dev',
      );
      expect(text, 'class A {}\n');
      expect(adapter.requests, hasLength(2));
      final contents = adapter.requests.first;
      expect(contents.queryParameters['ref'], 'dev');
      expect(contents.headers['authorization'], 'Bearer tok');
      final download = adapter.requests.last;
      expect(download.uri.toString(), 'https://gh-proxy.com/$_downloadUrl');
      expect(download.responseType, ResponseType.plain);
      expect(download.headers['authorization'], isNull);
    });

    test('关闭 gh-proxy 时直连原始地址', () async {
      adapter = FakeHttpAdapter.sequence(<FakeHandler>[
        FakeHttpAdapter.json(_downloadOnly(_downloadUrl)),
        FakeHttpAdapter.text('plain'),
      ]);
      final text = await create(useGhProxy: false).readFileText(owner: 'o', repo: 'r', path: 'lib/a.dart');
      expect(text, 'plain');
      expect(adapter.requests.last.uri.toString(), _downloadUrl);
    });

    test('二进制内容（含 NUL）→ 无法预览', () async {
      adapter = FakeHttpAdapter.sequence(<FakeHandler>[
        FakeHttpAdapter.json(_downloadOnly('https://raw.githubusercontent.com/o/r/main/b.bin')),
        FakeHttpAdapter.text('a\u0000b'),
      ]);
      final exception = await captureAppException(() => create().readFileText(owner: 'o', repo: 'r', path: 'b.bin'));
      expect(exception.userMessage, '该文件为二进制文件，无法预览');
      expect(exception, isNot(isA<ServerException>()));
    });

    test('content-type 非文本 → 无法预览', () async {
      adapter = FakeHttpAdapter.sequence(<FakeHandler>[
        FakeHttpAdapter.json(_downloadOnly('https://raw.githubusercontent.com/o/r/main/i.png')),
        FakeHttpAdapter.text('....', contentType: 'image/png'),
      ]);
      final exception = await captureAppException(() => create().readFileText(owner: 'o', repo: 'r', path: 'i.png'));
      expect(exception.userMessage, '该文件为二进制文件，无法预览');
    });

    test('base64 内容解码为非法 UTF-8 → 无法预览', () async {
      adapter = FakeHttpAdapter.json(<String, Object?>{
        'type': 'file',
        'content': base64Encode(<int>[0xFF, 0xFE, 0x00]),
        'encoding': 'base64',
      });
      final exception = await captureAppException(() => create().readFileText(owner: 'o', repo: 'r', path: 'x.bin'));
      expect(exception.userMessage, '该文件为二进制文件，无法预览');
    });

    test('既无内容也无下载地址 → 提示不支持预览', () async {
      adapter = FakeHttpAdapter.json(const <String, Object?>{'type': 'submodule', 'name': 'sub'});
      final exception = await captureAppException(() => create().readFileText(owner: 'o', repo: 'r', path: 'sub'));
      expect(exception.userMessage, contains('不支持在线预览'));
    });

    test('下载失败时映射为 AppException', () async {
      adapter = FakeHttpAdapter.sequence(<FakeHandler>[
        FakeHttpAdapter.json(_downloadOnly(_downloadUrl)),
        FakeHttpAdapter.json(const <String, Object?>{'message': 'Not Found'}, statusCode: 404),
      ]);
      final exception = await captureAppException(() => create().readFileText(owner: 'o', repo: 'r', path: 'a.dart'));
      expect(exception, isA<ServerException>());
    });
  });

  group('listContents', () {
    test('目录返回列表，文件返回单元素列表', () async {
      adapter = FakeHttpAdapter.sequence(<FakeHandler>[
        FakeHttpAdapter.json(<Object?>[
          <String, Object?>{'name': 'lib', 'path': 'lib', 'type': 'dir'},
          <String, Object?>{'name': 'a.dart', 'path': 'a.dart', 'type': 'file'},
        ]),
        FakeHttpAdapter.json(const <String, Object?>{'name': 'a.dart', 'path': 'a.dart', 'type': 'file'}),
        FakeHttpAdapter.json(const <String, Object?>{'name': 'b.dart', 'type': 'file'}),
      ]);
      final api = create();
      final dir = await api.listContents(owner: 'o', repo: 'r', path: '');
      expect(dir.map((c) => c.name), <String>['lib', 'a.dart']);
      expect(dir.first.isDir, isTrue);
      expect(adapter.requests.first.path, '/repos/o/r/contents');

      final file = await api.listContents(owner: 'o', repo: 'r', path: 'a.dart', ref: 'main');
      expect(file.single.isFile, isTrue);
      expect(adapter.requests.last.path, '/repos/o/r/contents/a.dart');
      expect(adapter.requests.last.queryParameters['ref'], 'main');

      await api.listContents(owner: 'o', repo: 'r', path: 'dir with space/a b.dart');
      expect(adapter.requests.last.path, '/repos/o/r/contents/dir%20with%20space/a%20b.dart');

      // `#`、中文、`?` 都按段编码，不会被误当成 fragment / query。
      await api.listContents(owner: 'o', repo: 'r', path: 'c#1/中文.dart?x');
      expect(adapter.requests.last.path, '/repos/o/r/contents/c%231/%E4%B8%AD%E6%96%87.dart%3Fx');
      expect(adapter.requests.last.queryParameters, isEmpty);
    });
  });
}
