import 'package:ming_store/core/database/library_models.dart';

/// 内存版 Library 仓库，记录删除调用。
class InMemoryLibraryRepository implements LibraryRepository {
  InMemoryLibraryRepository([List<LibraryEntry> initial = const []])
    : entries = {for (final entry in initial) entry.id: entry};

  final Map<String, LibraryEntry> entries;
  final List<String> deleted = [];

  @override
  Future<List<LibraryEntry>> getAll() async => entries.values.toList();

  @override
  Future<LibraryEntry?> getById(String id) async => entries[id];

  @override
  Future<List<LibraryEntry>> getByRepo(String owner, String repo) async =>
      entries.values.where((e) => e.owner == owner && e.repo == repo).toList();

  @override
  Future<void> upsert(LibraryEntry entry) async {
    entries[entry.id] = entry;
  }

  @override
  Future<void> deleteById(String id) async {
    deleted.add(id);
    entries.remove(id);
  }

  @override
  Future<void> deleteByRepo(String owner, String repo) async {
    entries.removeWhere((_, e) => e.owner == owner && e.repo == repo);
  }

  @override
  Future<void> clear() async => entries.clear();
}
