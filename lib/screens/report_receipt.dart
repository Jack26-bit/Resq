import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

enum ReportReceipt {
  awaitingReview('No responder action recorded'),
  seen('Seen by an authorized responder'),
  acknowledged('Acknowledged by an authorized responder');

  const ReportReceipt(this.label);
  final String label;

  static ReportReceipt fromData(Map<String, dynamic>? data) {
    if (data?['seenAt'] is! Timestamp || data?['seenBy'] is! String) {
      return awaitingReview;
    }
    return data?['acknowledgedAt'] is Timestamp &&
            data?['acknowledgedBy'] is String
        ? acknowledged
        : seen;
  }
}

class ReportReceiptStatus extends StatefulWidget {
  const ReportReceiptStatus(this.reportId, {super.key, this.responderUid});

  final String reportId;
  final String? responderUid;

  @override
  State<ReportReceiptStatus> createState() => _ReportReceiptStatusState();
}

class _ReportReceiptStatusState extends State<ReportReceiptStatus> {
  late final _receipt = FirebaseFirestore.instance
      .collection('sos_receipts')
      .doc(widget.reportId);
  late final _updates = _receipt.snapshots(includeMetadataChanges: true);
  bool _busy = false;
  String? _error;

  Future<void> _record(ReportReceipt current) async {
    final uid = widget.responderUid;
    if (uid == null || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final receipt = await transaction.get(_receipt);
        if (ReportReceipt.fromData(receipt.data()) != current) return;
        if (current == ReportReceipt.awaitingReview) {
          transaction.set(_receipt, {
            'seenAt': FieldValue.serverTimestamp(),
            'seenBy': uid,
          });
        } else if (current == ReportReceipt.seen) {
          transaction.update(_receipt, {
            'acknowledgedAt': FieldValue.serverTimestamp(),
            'acknowledgedBy': uid,
          });
        }
      }, timeout: const Duration(seconds: 15));
    } catch (_) {
      if (mounted) {
        setState(() => _error =
            'Could not confirm the action. Check access and connection, then retry.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _updates,
      builder: (context, snapshot) {
        final receipt = snapshot.data;
        if (snapshot.hasError ||
            receipt == null ||
            receipt.metadata.isFromCache ||
            receipt.metadata.hasPendingWrites) {
          return const Text('Responder receipt unavailable to verify');
        }
        final current = ReportReceipt.fromData(receipt.data());
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(liveRegion: true, child: Text(current.label)),
            if (widget.responderUid != null &&
                current != ReportReceipt.acknowledged)
              OutlinedButton(
                onPressed: _busy ? null : () => _record(current),
                child: Text(current == ReportReceipt.awaitingReview
                    ? 'Mark as seen'
                    : 'Acknowledge report'),
              ),
            if (_error != null)
              Semantics(liveRegion: true, child: Text(_error!)),
          ],
        );
      },
    );
  }
}
