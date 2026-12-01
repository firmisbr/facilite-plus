import 'package:drift/native.dart';
import 'package:facilite_plus/features/clients/data/repositories/clients_repository_impl.dart';
import 'package:facilite_plus/features/clients/domain/entities/client.dart';
import 'package:facilite_plus/services/database/drift/app_database.dart';
import 'package:facilite_plus/services/sync/sync_queue_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late ClientsRepositoryImpl repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = ClientsRepositoryImpl(
      database: db,
      syncQueue: SyncQueueRepository(db),
    );
  });

  tearDown(() async {
    await db.close();
  });

  test('editar cliente mantém o registro na lista do usuário', () async {
    const userId = 'user-1';
    final created = await repo.create(
      userId: userId,
      name: 'Maria',
      phone: '(11) 9 8765-4321',
      document: '123.456.789-00',
    );

    await repo.update(
      created.copyWith(
        name: 'Maria Silva',
        phone: '(11) 9 0000-0000',
        document: null,
        notes: 'atualizado',
      ),
    );

    final listed = await repo.watchAll(userId).first;
    expect(listed, hasLength(1));
    expect(listed.single.id, created.id);
    expect(listed.single.userId, userId);
    expect(listed.single.name, 'Maria Silva');
    expect(listed.single.phone, '11900000000');
    expect(listed.single.document, isNull);
    expect(listed.single.notes, 'atualizado');
  });

  test('copyWith consegue limpar telefone e CPF', () {
    const client = Client(
      id: 'c1',
      userId: 'u1',
      name: 'Ana',
      phone: '11999999999',
      document: '12345678900',
    );

    final cleared = client.copyWith(phone: null, document: null);
    expect(cleared.phone, isNull);
    expect(cleared.document, isNull);
    expect(cleared.userId, 'u1');
    expect(cleared.toSyncPayload()['id'], 'c1');
    expect(cleared.toSyncPayload()['user_id'], 'u1');
  });
}
