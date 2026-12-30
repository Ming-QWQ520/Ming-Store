import 'package:flutter_test/flutter_test.dart';
import 'package:ming_store/core/database/library_models.dart';
import 'package:ming_store/core/database/library_repository.dart';
import 'package:sqflite_common_ffi/sqflite_common_ffi.dart';

LibraryEntry entry(
  String owner,
  String repo,
  String fileName, {
  String tag = 'v1.0.0',
  DateTime? downloadedAt,
}) {
  return LibraryEntry(
    id: LibraryEntry.makeId(owner, repo, fileName),
    owner: owner,
    repo: repo,
    releaseTag: tag,
    fileName: fileName,
    localPath: '/tmp/${owner}_${repo}_${fileName}',
    sizeBytes: 1024,
    sha256: 'a' * 64,
    downloadedAt: downloadedAt ?? DateTime(2026, 1, 1),
    isApk: fileName.endsWith('.apk'),
    sourceUrl: 'https://github.com/$owner/$repo/releases/download/$tag/$fileName',
  );
}

void main() {
  late Database database;
  late SqfliteLibraryRepository repository;

  setUp(() async {
    databaseFactory = databaseFactoryFfi;
    database = await openDatabase(inMemoryDatabasePath);
    await database.execute('''
CREATE TABLE library_entries (
  id TEXT PRIMARY KEY,
  owner TEXT,
  repo TEXT,
  release_tag TEXT,
  file_name TEXT,
  local_path TEXT,
  size_bytes INTEGER,
  sha256 TEXT,
  downloaded_at TEXT,
  is_apk INTEGER,
  source_url TEXT
)''');
    repository = SqfliteLibraryRepository(database: () async => database);
  });

  tearDown(() async {
    await database.close();
  });

  test('makeId 生成 owner_repo_file 的安全形式', () {
    expect(LibraryEntry.makeId('o', 'r', 'a.apk'), 'o__r__a.apk');
    expect(LibraryEntry.makeId('Ming QWQ', 'my-repo', 'App 1.zip'), 'Ming_QWQ__my-repo__App_1.zip');
  });

  test('upsert 后 getAll / getById / getByRepo 返回完整条目', () async {
    final a = entry('o', 'r', 'a.apk');
    final b = entry('o', 'r', 'b.zip', downloadedAt: DateTime(2026, 2, 1));
    final c = entry('other', 'repo', 'c.apk');
    await repository.upsert(a);
    await repository.upsert(b);
    await repository.upsert(c);

    final all = await repository.getAll();
    expect(all.map((e) => e.id), [b.id, a.id, c.id], reason: '按下载时间倒序');
    final fetched = (await repository.getById(a.id))!;
    expect(fetched.toMap(), a.toMap());
    expect(fetched.isApk, isTrue);
    final ofRepo = await repository.getByRepo('o', 'r');
    expect(ofRepo.map((e) => e.id), [b.id, a.id]);
    // ofRepo 按下载时间倒序：b.zip（2 月）在前、a.apk（1 月）在后
    expect(ofRepo.first.isApk, isFalse, reason: 'is_apk 为 0 时解析为 false');
    expect(ofRepo.last.isApk, isTrue, reason: 'is_apk 为 1 时解析为 true');
    expect(await repository.getById('missing'), isNull);
  });

  test('相同 id 的 upsert 覆盖旧记录', () async {
    final original = entry('o', 'r', 'a.apk');
    final updated = entry('o', 'r', 'a.apk', tag: 'v2.0.0', downloadedAt: DateTime(2026, 3, 1));
    await repository.upsert(original);
    await repository.upsert(updated);
    final all = await repository.getAll();
    expect(all, hasLength(1));
    expect(all.single.releaseTag, 'v2.0.0');
    expect(all.single.downloadedAt, DateTime(2026, 3, 1));
  });

  test('deleteById 只删除指定条目', () async {
    final a = entry('o', 'r', 'a.apk');
    final b = entry('o', 'r', 'b.apk');
    await repository.upsert(a);
    await repository.upsert(b);
    await repository.deleteById(a.id);
    expect((await repository.getAll()).map((e) => e.id), [b.id]);
  });

  test('deleteByRepo 删除整个仓库的条目', () async {
    await repository.upsert(entry('o', 'r', 'a.apk'));
    await repository.upsert(entry('o', 'r', 'b.apk'));
    await repository.upsert(entry('x', 'y', 'a.apk'));
    await repository.deleteByRepo('o', 'r');
    expect((await repository.getAll()).map((e) => e.fullName), ['x/y']);
  });

  test('clear 清空全部条目', () async {
    await repository.upsert(entry('o', 'r', 'a.apk'));
    await repository.upsert(entry('x', 'y', 'a.apk'));
    await repository.clear();
    expect(await repository.getAll(), isEmpty);
  });

  test('LibraryEntry.fromMap 对缺失字段使用安全默认值', () {
    final parsed = LibraryEntry.fromMap(const {'id': 'only-id'});
    expect(parsed.id, 'only-id');
    expect(parsed.owner, '');
    expect(parsed.sizeBytes, 0);
    expect(parsed.downloadedAt, DateTime.fromMillisecondsSinceEpoch(0));
    expect(parsed.isApk, isFalse);
    expect(parsed.fullName, '/');
  });
}
