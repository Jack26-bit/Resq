import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'report_receipt.dart';

class ResponderInboxScreen extends StatefulWidget {
  const ResponderInboxScreen({super.key, this.localPreview = true});

  final bool localPreview;

  @override
  State<ResponderInboxScreen> createState() => _ResponderInboxScreenState();
}

class _ResponderInboxScreenState extends State<ResponderInboxScreen> {
  late final _access = FirebaseAuth.instance.idTokenChanges().asyncMap(
    (user) async {
      if (user == null) return null;
      final token = await user.getIdTokenResult();
      return token.claims?['responder'] == true ? user.uid : null;
    },
  );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            title: Text(widget.localPreview
                ? 'Test responder inbox'
                : 'Responder inbox')),
        body: StreamBuilder<String?>(
          stream: _access,
          builder: (context, access) {
            if (access.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            final uid = access.data;
            if (access.hasError || uid == null) {
              return const Center(
                  child: Text('Authorized responder account required.'));
            }
            return _Inbox(key: ValueKey(uid), uid: uid);
          },
        ),
      );
}

class _Inbox extends StatefulWidget {
  const _Inbox({super.key, required this.uid});
  final String uid;

  @override
  State<_Inbox> createState() => _InboxState();
}

class _InboxState extends State<_Inbox> {
  late final _reports = FirebaseFirestore.instance
      .collection('sos_reports')
      .orderBy('timestamp', descending: true)
      .limit(50)
      .snapshots(includeMetadataChanges: true);

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _reports,
      builder: (context, snapshot) {
        final reports = snapshot.data;
        if (snapshot.hasError) {
          return const Center(
              child: Text('Inbox unavailable. Check your access and reopen.'));
        }
        if (reports == null) {
          return const Center(child: CircularProgressIndicator());
        }
        if (reports.metadata.isFromCache) {
          return const Center(
              child: Text('Connect to the service to verify access.'));
        }
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text('Acknowledgement records an account action. '
                'It does not dispatch help.'),
            if (reports.docs.isEmpty) const Text('No reports in this inbox.'),
            for (final report in reports.docs)
              if (!report.metadata.hasPendingWrites)
                _ReportCard(
                    key: ValueKey(report.id), report: report, uid: widget.uid),
          ],
        );
      },
    );
  }
}

class _ReportCard extends StatelessWidget {
  const _ReportCard({super.key, required this.report, required this.uid});
  final QueryDocumentSnapshot<Map<String, dynamic>> report;
  final String uid;

  @override
  Widget build(BuildContext context) {
    final data = report.data();
    final stamp = data['timestamp'];
    final time = stamp is Timestamp ? stamp.toDate().toLocal() : null;
    final location = data['location'];
    final expected = data['expectedAttachments'];
    final attachments = data['media_attachments'];
    final attachmentCount = attachments is List ? attachments.length : 0;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${data['criticality'] ?? 'Report'}',
                style: Theme.of(context).textTheme.titleMedium),
            Text('Report ID: ${report.id}'),
            Text(time == null ? 'Report time unavailable' : 'Reported $time'),
            Text('${data['description'] ?? 'No description'}'),
            Text(location is Map
                ? 'Approximate location: ${location['latitude']}, ${location['longitude']}'
                : 'No location included'),
            Text(expected is int
                ? '$attachmentCount of $expected attachments listed by the service'
                : '$attachmentCount attachments listed. Expected count unavailable.'),
            ReportReceiptStatus(report.id, responderUid: uid),
          ],
        ),
      ),
    );
  }
}
