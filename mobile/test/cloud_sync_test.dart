import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kade_pos/data/businesses.dart';
import 'package:kade_pos/data/cloud_sync.dart';
import 'package:kade_pos/data/models.dart';
import 'package:kade_pos/state/app_state.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Stands in for the hidden app folder in the user's Google Drive.
class FakeFolder implements CloudFolder {
  final files = <String, (String name, String content, Map<String, String> props)>{};
  int uploads = 0;
  @override
  Future<List<CloudFile>> list() async => [for (final e in files.entries) CloudFile(e.key, e.value.$1, e.value.$3, null)];
  @override
  Future<String> download(String id) async => files[id]!.$2;
  @override
  Future<String> upload(String name, String content, Map<String, String> props, {String? id}) async {
    uploads++;
    id ??= 'f${files.length + 1}';
    files[id] = (name, content, props);
    return id;
  }

  @override
  Future<void> delete(String id) async => files.remove(id);
}

Future<AppState> phone(FakeFolder drive, String email) async {
  sqfliteFfiInit();
  final dir = Directory.systemTemp.createTempSync('kade_cloud');
  addTearDown(() => dir.deleteSync(recursive: true));
  final app = AppState(await BusinessRegistry.open(factory: databaseFactoryFfi, dir: dir.path),
      cloudFolder: () => drive, cloudSignIn: () async => email);
  await app.load();
  return app;
}

void main() {
  test('sign in on a new phone brings back every business with its data', () async {
    final drive = FakeFolder();
    final a = await phone(drive, 'nimal@gmail.com');
    await a.createBusiness(type: BusinessType.grocery, name: 'Lanka Mini Mart', ownerName: 'Nimal', demo: true);
    await a.createBusiness(type: BusinessType.services, name: 'Nimal Salon', ownerName: 'Nimal');
    expect(await a.connectCloud(), 0);
    expect(a.cloudEmail, 'nimal@gmail.com');
    expect(drive.files.length, 2);
    expect(a.syncError, isNull);

    // Nothing changed: nothing is uploaded again.
    final before = drive.uploads;
    await a.syncNow();
    expect(drive.uploads, before);

    // A change in the open business (the salon, made last) is saved.
    expect(a.config!.shopName, 'Nimal Salon');
    await a.repo.addExpense(category: 'Transport', amountCents: 1500, staffId: a.staff!.id);
    await a.syncNow();
    expect(drive.uploads, before + 1);

    // New phone: the first page offers Google sign-in.
    final b = await phone(drive, 'nimal@gmail.com');
    expect(b.config, isNull);
    expect(await b.connectCloud(), 2);
    expect(b.businesses.map((x) => x.name).toSet(), {'Lanka Mini Mart', 'Nimal Salon'});
    expect(b.config, isNotNull, reason: 'opens a restored business straight away');
    final mart = b.businesses.firstWhere((x) => x.name == 'Lanka Mini Mart');
    await b.openBusiness(mart);
    expect((await b.repo.products()).length, greaterThan(20));
    await b.openBusiness(b.businesses.firstWhere((x) => x.name == 'Nimal Salon'));
    expect((await b.repo.expensesBetween(DateTime(2000), DateTime(2100))).single.amountCents, 1500);
    expect(drive.uploads, before + 1, reason: 'restoring does not upload the same data back');

    // Deleting a business removes the cloud copy too, so it does not come back.
    await b.deleteBusiness(b.businesses.firstWhere((x) => x.name == 'Nimal Salon'));
    expect(drive.files.length, 1);

    await b.disconnectCloud();
    expect(b.cloudEmail, isNull);
  });
}
