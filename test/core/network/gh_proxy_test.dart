import 'package:flutter_test/flutter_test.dart';
import 'package:ming_store/core/network/gh_proxy.dart';

void main() {
  group('GhProxy', () {
    test('prefix 固定为 gh-proxy.com', () {
      expect(GhProxy.prefix, 'https://gh-proxy.com/');
    });

    test('开启加速时为 GitHub 资源添加前缀', () {
      const url = 'https://github.com/o/r/releases/download/v1/app.apk';
      expect(GhProxy.wrap(url, enabled: true), 'https://gh-proxy.com/$url');
    });

    test('关闭加速时原样返回', () {
      const url = 'https://raw.githubusercontent.com/o/r/main/README.md';
      expect(GhProxy.wrap(url, enabled: false), url);
    });

    test('空地址与非 GitHub 地址不处理', () {
      expect(GhProxy.wrap('', enabled: true), '');
      const other = 'https://img.shields.io/badge/x-y-blue';
      expect(GhProxy.wrap(other, enabled: true), other);
      expect(GhProxy.isSupported(other), isFalse);
    });

    test('已加速的地址不会重复添加前缀', () {
      const proxied = 'https://gh-proxy.com/https://github.com/o/r';
      expect(GhProxy.wrap(proxied, enabled: true), proxied);
      expect(GhProxy.isProxied(proxied), isTrue);
    });

    test('unwrap 去掉前缀，非加速地址原样返回', () {
      expect(
        GhProxy.unwrap('https://gh-proxy.com/https://github.com/o/r'),
        'https://github.com/o/r',
      );
      expect(GhProxy.unwrap('https://github.com/o/r'), 'https://github.com/o/r');
    });

    test('支持的域名均可加速', () {
      for (final host in GhProxy.supportedHosts) {
        expect(GhProxy.isSupported('${host}a/b'), isTrue, reason: host);
      }
      expect(GhProxy.isSupported('http://github.com/a/b'), isFalse);
    });
  });
}
