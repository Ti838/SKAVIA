import 'package:flutter_test/flutter_test.dart';
import 'package:skavia/features/chat/data/datasources/chat_remote_datasource.dart';
import 'package:skavia/features/chat/data/models/chat_message_model.dart';

void main() {
  Map<String, dynamic> row(String id, {String? company}) => {
    'conversation_id': id,
    'participant_one': 'client',
    'participant_two': 'admin',
    'last_message_at': '2026-12-01T10:00:00Z',
    'company_desk_user_id': company,
    'other_name': 'Admin Person',
  };

  test('looking up a pair never returns the company desk chat', () {
    final picked = ChatRemoteDataSource.ordinaryChat([
      row('desk', company: 'admin'),
      row('booking'),
    ]);
    expect(picked?['conversation_id'], 'booking');
    expect(
      ChatRemoteDataSource.ordinaryChat([row('desk', company: 'admin')]),
      isNull,
    );
  });

  test('the user sees SKAVIA Company, the company side sees the user', () {
    final mine = row('desk', company: 'admin');
    ChatRemoteDataSource.applyCompanyDeskView(
      mine,
      userId: 'client',
      newestMessageAt: '2026-12-05T10:00:00Z',
    );
    final forClient = ConversationModel.fromJson(mine);
    expect(forClient.otherParticipantName, companyDeskName());
    expect(forClient.isCompanyDeskFor('client'), isTrue);
    expect(forClient.lastMessageAt.toUtc(), DateTime.utc(2026, 12, 5, 10));

    final theirs = row('desk', company: 'admin')..['other_name'] = 'Client';
    ChatRemoteDataSource.applyCompanyDeskView(theirs, userId: 'admin');
    final forAdmin = ConversationModel.fromJson(theirs);
    expect(forAdmin.otherParticipantName, 'Client');
    expect(forAdmin.isCompanyDeskFor('admin'), isFalse);
  });

  test('an ordinary chat is left as it is', () {
    final booking = row('booking');
    ChatRemoteDataSource.applyCompanyDeskView(
      booking,
      userId: 'client',
      newestMessageAt: '2026-12-05T10:00:00Z',
    );
    expect(booking['other_name'], 'Admin Person');
    expect(booking['last_message_at'], '2026-12-01T10:00:00Z');
  });
}
