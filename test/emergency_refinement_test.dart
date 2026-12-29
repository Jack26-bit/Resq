import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resqnet/screens/emergency_tools.dart';
import 'package:resqnet/screens/report_receipt.dart';
import 'package:resqnet/services/sos_outbox.dart';

void main() {
  test('device states distinguish upload, store, and exhausted attempts', () {
    final now = DateTime.utc(2026, 1);
    final report = SosOutbox.create('report', {'ownerUid': 'test'}, now);
    expect(report.deviceStatus(now, uploading: false),
        contains('Waiting to send'));
    expect(report.deviceStatus(now, uploading: true), startsWith('Uploading'));
    expect(report.failed(now).deviceStatus(now, uploading: false),
        contains('Waiting to retry'));
    expect(report.acknowledged(now).deviceStatus(now, uploading: false),
        contains('Human receipt unconfirmed'));
    expect(report.deviceStatus(now.add(SosOutbox.ttl), uploading: false),
        contains('expired'));
  });

  test('legacy report status cannot stand in for receipts', () {
    final stamp = Timestamp.now();
    expect(ReportReceipt.fromData({'status': 'RESPONDING'}),
        ReportReceipt.awaitingReview);
    expect(ReportReceipt.fromData({'acknowledgedAt': stamp}),
        ReportReceipt.awaitingReview);
    final seen = {'seenAt': stamp, 'seenBy': 'test-responder'};
    expect(ReportReceipt.fromData(seen), ReportReceipt.seen);
    expect(
        ReportReceipt.fromData({
          ...seen,
          'acknowledgedAt': stamp,
          'acknowledgedBy': 'test-responder',
        }),
        ReportReceipt.acknowledged);
  });

  testWidgets('sharing can copy a reviewed message without reading location',
      (tester) async {
    final copied = <Object?>[];
    final binding =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    binding.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied.add(call.arguments);
      return null;
    });
    addTearDown(
        () => binding.setMockMethodCallHandler(SystemChannels.platform, null));
    await tester.pumpWidget(const MaterialApp(home: TrustedShareScreen()));
    expect(copied, isEmpty);
    await tester.enterText(find.byType(TextField), 'Fictional drill message');
    await tester.tap(find.text('Copy message'));
    await tester.pump();
    expect(copied, [
      {'text': 'Fictional drill message'}
    ]);
    expect(find.textContaining('Copied.'), findsOneWidget);
  });
}
