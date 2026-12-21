import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

import 'businesses.dart';
import 'models.dart';
import 'repo.dart';

/// One saved business in the user's cloud folder.
class CloudFile {
  final String id, name;
  final Map<String, String> props;
  final DateTime? modified;
  CloudFile(this.id, this.name, this.props, this.modified);
  String? get businessId => props['business_id'];
}

/// A private folder in the user's own cloud storage. Only this app can see it.
abstract class CloudFolder {
  Future<List<CloudFile>> list();
  Future<String> download(String id);

  /// Creates the file when [id] is null, otherwise replaces it. Returns the file id.
  Future<String> upload(String name, String content, Map<String, String> props, {String? id});
  Future<void> delete(String id);
}

/// The hidden app folder in Google Drive ("appDataFolder"). It does not use up the
/// user's view of Drive and other apps cannot read it.
class GoogleDriveFolder implements CloudFolder {
  final Future<String> Function() token;
  final http.Client client;
  GoogleDriveFolder(this.token, {http.Client? client}) : client = client ?? http.Client();

  static const _api = 'https://www.googleapis.com/drive/v3';
  static const _upload = 'https://www.googleapis.com/upload/drive/v3';

  Future<Map<String, String>> _headers() async => {'Authorization': 'Bearer ${await token()}'};

  void _check(http.Response r) {
    if (r.statusCode >= 300) throw PosException('Google Drive said ${r.statusCode}: ${r.body.length > 200 ? r.body.substring(0, 200) : r.body}');
  }

  @override
  Future<List<CloudFile>> list() async {
    final r = await client.get(
        Uri.parse('$_api/files?spaces=appDataFolder&pageSize=200&fields=files(id,name,modifiedTime,appProperties)'),
        headers: await _headers());
    _check(r);
    return [
      for (final f in (jsonDecode(r.body)['files'] as List))
        CloudFile(f['id'] as String, f['name'] as String, Map<String, String>.from((f['appProperties'] ?? {}) as Map),
            DateTime.tryParse((f['modifiedTime'] ?? '') as String)),
    ];
  }

  @override
  Future<String> download(String id) async {
    final r = await client.get(Uri.parse('$_api/files/$id?alt=media'), headers: await _headers());
    _check(r);
    return utf8.decode(r.bodyBytes);
  }

  @override
  Future<String> upload(String name, String content, Map<String, String> props, {String? id}) async {
    const boundary = 'kade_pos_boundary_7f3a';
    final meta = {'name': name, 'appProperties': props, if (id == null) 'parents': ['appDataFolder']};
    final body = '--$boundary\r\nContent-Type: application/json; charset=UTF-8\r\n\r\n${jsonEncode(meta)}\r\n'
        '--$boundary\r\nContent-Type: application/json\r\n\r\n$content\r\n--$boundary--';
    final uri = Uri.parse(id == null ? '$_upload/files?uploadType=multipart&fields=id' : '$_upload/files/$id?uploadType=multipart&fields=id');
    final req = http.Request(id == null ? 'POST' : 'PATCH', uri)
      ..headers.addAll(await _headers())
      ..headers['Content-Type'] = 'multipart/related; boundary=$boundary'
      ..bodyBytes = utf8.encode(body);
    final r = await http.Response.fromStream(await client.send(req));
    if (r.statusCode == 404 && id != null) return upload(name, content, props); // deleted on Drive: make it again
    _check(r);
    return jsonDecode(r.body)['id'] as String;
  }

  @override
  Future<void> delete(String id) async {
    final r = await client.delete(Uri.parse('$_api/files/$id'), headers: await _headers());
    if (r.statusCode != 404) _check(r);
  }
}

/// Keeps a copy of every business on this phone in the user's cloud folder, and
/// brings businesses back on a new phone after signing in with the same account.
class CloudSync {
  final BusinessRegistry registry;
  final CloudFolder folder;
  CloudSync(this.registry, this.folder);

  static String fileName(String businessId) => 'kade-business-$businessId.json';
  static String _hash(String s) => sha1.convert(utf8.encode(s)).toString();

  /// Saves every business that changed since the last save. [open] is the business
  /// already open in the app, so its database is not opened twice. Returns how many were saved.
  Future<int> pushAll({Repo? open, String? openId}) async {
    var saved = 0;
    for (final b in await registry.list()) {
      final mine = b.id == openId && open != null;
      final repo = mine ? open : Repo(await registry.openDb(b));
      try {
        final json = await repo.exportBackup(stamp: false);
        final hash = _hash(json);
        final known = await registry.cloudFile(b.id);
        if (known != null && known['hash'] == hash) continue;
        final id = await folder.upload(fileName(b.id), json, {'business_id': b.id, 'name': b.name, 'type': b.type.name},
            id: known?['file_id'] as String?);
        await registry.setCloudFile(b.id, id, hash);
        saved++;
      } finally {
        if (!mine) await repo.db.close();
      }
    }
    return saved;
  }

  /// Brings back every business saved in the cloud that is not on this phone yet.
  /// Returns the restored businesses.
  Future<List<BusinessEntry>> pullMissing() async {
    final here = {for (final b in await registry.list()) b.id};
    final restored = <BusinessEntry>[];
    for (final f in await folder.list()) {
      final id = f.businessId;
      if (id == null || here.contains(id)) continue;
      final json = await folder.download(f.id);
      final type = BusinessType.values.asNameMap()[f.props['type']] ?? BusinessType.retail;
      final b = await registry.add(f.props['name'] ?? 'Business', type, id: id);
      final db = await registry.openDb(b);
      try {
        final repo = Repo(db);
        await repo.importBackup(json);
        final cfg = await repo.config();
        if (cfg != null && cfg.shopName != b.name) await registry.update(b.id, name: cfg.shopName, type: cfg.type);
        await registry.setCloudFile(id, f.id, _hash(await repo.exportBackup(stamp: false)));
      } catch (_) {
        await db.close();
        await registry.remove(b);
        rethrow;
      }
      await db.close();
      restored.add(b);
      here.add(id);
    }
    return restored;
  }

  /// Removes a deleted business from the cloud too, so it does not come back.
  Future<void> forget(String businessId) async {
    final known = await registry.cloudFile(businessId);
    if (known != null) await folder.delete(known['file_id'] as String);
    for (final f in await folder.list()) {
      if (f.businessId == businessId) await folder.delete(f.id);
    }
  }
}
