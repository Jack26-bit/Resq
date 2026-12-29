import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

const _starterNeighborhood = 'Banjara Layout';
const _postKinds = {
  'update': 'Neighborhood update',
  'highlight': 'What’s good here',
  'request': 'Help request',
  'safety': 'Safety update',
};

class CommunityScreen extends StatelessWidget {
  const CommunityScreen({super.key, this.safetyOnly = false});

  final bool safetyOnly;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Text(safetyOnly ? 'Neighborhood safety' : 'Community'),
          actions: [
            IconButton(
              tooltip: 'Community guidelines',
              icon: const Icon(Icons.info_outline),
              onPressed: () => showDialog<void>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('Community guidelines'),
                  content: const Text(
                    'Share useful updates, acknowledge good work, and treat neighbors respectfully. Use fictional details in this demo and leave out exact addresses and contact information. Label safety updates with what you know. Verify urgent information with official sources and contact emergency services if someone is in immediate danger.',
                  ),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Done'))
                  ],
                ),
              ),
            ),
          ],
        ),
        body: StreamBuilder<User?>(
          stream: FirebaseAuth.instance.authStateChanges(),
          builder: (context, snapshot) {
            final user = snapshot.data;
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            return user == null
                ? const Center(
                    child: Text('Sign in to view community requests.'))
                : _Neighborhood(
                    key: ValueKey(user.uid),
                    uid: user.uid,
                    safetyOnly: safetyOnly);
          },
        ),
      );
}

class _Neighborhood extends StatefulWidget {
  const _Neighborhood({super.key, required this.uid, required this.safetyOnly});

  final String uid;
  final bool safetyOnly;

  @override
  State<_Neighborhood> createState() => _NeighborhoodState();
}

class _NeighborhoodState extends State<_Neighborhood> {
  late final _profile =
      FirebaseFirestore.instance.collection('users').doc(widget.uid);
  late final _settings = _profile.snapshots();
  bool _switching = false;

  Future<void> _changeNeighborhood(String current) async {
    var name = current;
    final choice = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Choose a neighborhood'),
        scrollable: true,
        content: TextFormField(
          initialValue: current,
          maxLength: 60,
          onChanged: (value) => name = value,
          decoration: const InputDecoration(labelText: 'Neighborhood name'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () {
                final trimmed = name.trim().replaceAll(RegExp(r'\s+'), ' ');
                if (trimmed.isNotEmpty && trimmed.length <= 60) {
                  Navigator.pop(context, trimmed);
                }
              },
              child: const Text('Open feed')),
        ],
      ),
    );
    if (!mounted ||
        choice == null ||
        choice == current ||
        FirebaseAuth.instance.currentUser?.uid != widget.uid) {
      return;
    }
    setState(() => _switching = true);
    try {
      await _profile.set({'neighborhood': choice}, SetOptions(merge: true));
    } on FirebaseException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Could not save your neighborhood. Try again.')));
      }
    } finally {
      if (mounted) setState(() => _switching = false);
    }
  }

  @override
  Widget build(BuildContext context) =>
      StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: _settings,
        builder: (context, snapshot) {
          if (!snapshot.hasData && !snapshot.hasError) {
            return const Center(child: CircularProgressIndicator());
          }
          final saved = snapshot.data?.data()?['neighborhood'];
          final name =
              saved is String && saved.trim().isNotEmpty && saved.length <= 60
                  ? saved.trim()
                  : _starterNeighborhood;
          final area = Uri.encodeComponent(
              name.toLowerCase().replaceAll(RegExp(r'\s+'), '-'));
          final neighborhood =
              FirebaseFirestore.instance.collection('neighborhoods').doc(area);
          return _RequestFeed(
            key: ValueKey(area),
            uid: widget.uid,
            safetyOnly: widget.safetyOnly,
            name: name,
            requests: area == 'banjara-layout'
                ? FirebaseFirestore.instance.collection('community_requests')
                : neighborhood.collection('community_requests'),
            membership: neighborhood.collection('volunteers').doc(widget.uid),
            onChangeNeighborhood:
                _switching ? null : () => _changeNeighborhood(name),
          );
        },
      );
}

typedef _RequestDraft = ({String title, String details, String kind});

class _RequestFeed extends StatefulWidget {
  const _RequestFeed(
      {super.key,
      required this.uid,
      required this.name,
      required this.requests,
      required this.membership,
      required this.safetyOnly,
      this.onChangeNeighborhood});

  final String uid;
  final String name;
  final bool safetyOnly;
  final CollectionReference<Map<String, dynamic>> requests;
  final DocumentReference<Map<String, dynamic>> membership;
  final VoidCallback? onChangeNeighborhood;

  @override
  State<_RequestFeed> createState() => _RequestFeedState();
}

class _RequestFeedState extends State<_RequestFeed> {
  late final _feed = (widget.safetyOnly
          ? widget.requests.where('kind', isEqualTo: 'safety')
          : widget.requests)
      .orderBy('createdAt', descending: true)
      .limit(40)
      .snapshots(includeMetadataChanges: true);
  _RequestDraft? _draft;
  bool _posting = false;
  late final _membership =
      widget.membership.snapshots(includeMetadataChanges: true);
  bool _savingMembership = false;

  Future<void> _setVolunteer(bool join) async {
    if (_savingMembership ||
        FirebaseAuth.instance.currentUser?.uid != widget.uid) {
      return;
    }
    setState(() => _savingMembership = true);
    try {
      if (join) {
        await widget.membership.set({'joinedAt': FieldValue.serverTimestamp()});
      } else {
        await widget.membership.delete();
      }
    } on FirebaseException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Could not update volunteer membership.')));
      }
    } finally {
      if (mounted) setState(() => _savingMembership = false);
    }
  }

  Future<void> _newRequest() async {
    final draft = await showDialog<_RequestDraft>(
      context: context,
      builder: (_) =>
          _RequestEditor(draft: _draft, safetyOnly: widget.safetyOnly),
    );
    if (!mounted ||
        draft == null ||
        FirebaseAuth.instance.currentUser?.uid != widget.uid) {
      return;
    }
    setState(() {
      _posting = true;
      _draft = draft;
    });
    try {
      await widget.requests.add({
        'ownerUid': widget.uid,
        'title': draft.title,
        'details': draft.details,
        'createdAt': FieldValue.serverTimestamp(),
        'status': 'open',
        'kind': draft.kind,
      });
      _draft = null;
    } on FirebaseException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Could not post. Open New post to retry your draft.'),
        ));
      }
    } finally {
      if (mounted) setState(() => _posting = false);
    }
  }

  @override
  Widget build(BuildContext context) =>
      StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _feed,
        builder: (context, snapshot) {
          final result = snapshot.data;
          final docs = result?.docs ?? [];
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                itemCount: 1 + docs.length,
                itemBuilder: (context, index) {
                  if (index > 0) {
                    final request = docs[index - 1];
                    return _RequestCard(
                      key: ValueKey(request.id),
                      request: request,
                      uid: widget.uid,
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(widget.name,
                          style: Theme.of(context).textTheme.displayMedium),
                      Wrap(
                        spacing: 8,
                        children: [
                          TextButton(
                              onPressed: widget.onChangeNeighborhood,
                              child: const Text('Change neighborhood')),
                          TextButton.icon(
                            icon: const Icon(Icons.map_outlined),
                            onPressed: () =>
                                Navigator.of(context).pushNamed('/nearby'),
                            label: const Text('Nearby places'),
                          ),
                          if (!widget.safetyOnly)
                            TextButton.icon(
                              icon: const Icon(Icons.warning_amber_rounded),
                              onPressed: () =>
                                  Navigator.of(context).pushNamed('/disaster'),
                              label: const Text('Safety updates'),
                            ),
                        ],
                      ),
                      if (widget.safetyOnly)
                        OutlinedButton.icon(
                          onPressed: () =>
                              Navigator.of(context).pushNamed('/sos'),
                          icon: const Icon(Icons.sos),
                          label: const Text('Open SOS report'),
                        )
                      else
                        Card(
                          child: StreamBuilder<
                              DocumentSnapshot<Map<String, dynamic>>>(
                            stream: _membership,
                            builder: (context, snapshot) {
                              final membership = snapshot.data;
                              final joined = membership?.exists ?? false;
                              return ListTile(
                                leading: const Icon(
                                    Icons.volunteer_activism_outlined),
                                title: Text(snapshot.hasError
                                    ? 'Membership unavailable'
                                    : joined
                                        ? 'Neighborhood volunteer'
                                        : 'Volunteer in this neighborhood'),
                                subtitle: Text(joined
                                    ? 'Your membership is active in this feed.'
                                    : 'Join to mark this as a community you can help.'),
                                trailing: TextButton(
                                  onPressed: membership == null ||
                                          _savingMembership ||
                                          membership.metadata.hasPendingWrites
                                      ? null
                                      : () => _setVolunteer(!joined),
                                  child: Text(joined ? 'Leave' : 'Join'),
                                ),
                              );
                            },
                          ),
                        ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: _posting ? null : _newRequest,
                        icon: const Icon(Icons.add),
                        label: Text(_posting
                            ? 'Posting…'
                            : widget.safetyOnly
                                ? 'Share a safety update'
                                : 'New post'),
                      ),
                      const SizedBox(height: 16),
                      if (snapshot.hasError)
                        const Text(
                            'The feed is unavailable. Reopen Community to retry.')
                      else if (result == null)
                        const LinearProgressIndicator(
                            semanticsLabel: 'Loading neighborhood posts')
                      else ...[
                        if (result.metadata.isFromCache)
                          const Text('Showing cached posts.'),
                        if (docs.isEmpty)
                          Text(widget.safetyOnly
                              ? 'No neighborhood safety posts in this feed.'
                              : 'No posts yet. Share a fictional update or ask for help with a training activity.'),
                      ],
                    ],
                  );
                },
              ),
            ),
          );
        },
      );
}

class _RequestEditor extends StatefulWidget {
  const _RequestEditor({this.draft, required this.safetyOnly});

  final _RequestDraft? draft;
  final bool safetyOnly;

  @override
  State<_RequestEditor> createState() => _RequestEditorState();
}

class _RequestEditorState extends State<_RequestEditor> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.draft?.title);
  late final _details = TextEditingController(text: widget.draft?.details);
  late String _kind =
      widget.safetyOnly ? 'safety' : widget.draft?.kind ?? 'update';

  @override
  void dispose() {
    _title.dispose();
    _details.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('New neighborhood post'),
        scrollable: true,
        content: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!widget.safetyOnly)
                DropdownButtonFormField<String>(
                  initialValue: _kind,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Post type'),
                  items: [
                    for (final entry in _postKinds.entries)
                      DropdownMenuItem(
                          value: entry.key, child: Text(entry.value)),
                  ],
                  onChanged: (value) {
                    if (value != null) _kind = value;
                  },
                ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _title,
                maxLength: 80,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(labelText: 'Title'),
                validator: (text) => (text?.trim().length ?? 0) < 3
                    ? 'Enter a title with at least 3 characters.'
                    : null,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _details,
                minLines: 2,
                maxLines: 4,
                maxLength: 500,
                decoration: const InputDecoration(
                    labelText: 'What would you like to share?'),
                validator: (text) => (text?.trim().length ?? 0) < 10
                    ? 'Enter at least 10 characters.'
                    : null,
              ),
              const Text(
                  'Use fictional details and leave out private information.'),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              if (_form.currentState!.validate()) {
                Navigator.pop(context, (
                  title: _title.text.trim(),
                  details: _details.text.trim(),
                  kind: _kind
                ));
              }
            },
            child: const Text('Post'),
          ),
        ],
      );
}

class _RequestCard extends StatefulWidget {
  const _RequestCard({super.key, required this.request, required this.uid});

  final QueryDocumentSnapshot<Map<String, dynamic>> request;
  final String uid;

  @override
  State<_RequestCard> createState() => _RequestCardState();
}

class _RequestCardState extends State<_RequestCard> {
  late final _offers = widget.request.reference.collection('offers');
  late final _myOffer = _offers.doc(widget.uid);
  late final _offerState = _myOffer.snapshots(includeMetadataChanges: true);
  late final _ownerOffers = _offers.snapshots(includeMetadataChanges: true);
  bool _saving = false;

  Future<void> _save(Future<void> Function() action) async {
    if (_saving || FirebaseAuth.instance.currentUser?.uid != widget.uid) return;
    setState(() => _saving = true);
    try {
      await action();
    } on FirebaseException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              'Could not save the change. Check the current request and try again.'),
        ));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.request.data();
    final mine = data['ownerUid'] == widget.uid;
    final open = data['status'] == 'open';
    final kind = data['kind'] as String? ?? 'request';
    final theme = Theme.of(context);
    final postedAt = (data['createdAt'] as Timestamp?)?.toDate();
    final localization = MaterialLocalizations.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_postKinds[kind] ?? 'Neighborhood update',
                style: theme.textTheme.labelMedium),
            const SizedBox(height: 4),
            Text(data['title'] as String, style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(data['details'] as String),
            const SizedBox(height: 8),
            if (postedAt != null)
              Text(
                  '${localization.formatShortDate(postedAt)} · ${localization.formatTimeOfDay(TimeOfDay.fromDateTime(postedAt))}',
                  style: theme.textTheme.bodySmall),
            Text(
              widget.request.metadata.hasPendingWrites
                  ? 'Sync pending'
                  : kind == 'safety'
                      ? 'Shared by a neighbor · Verify with official sources'
                      : kind != 'request'
                          ? 'Shared by a neighbor'
                          : open
                              ? 'Open'
                              : 'Closed',
              style: theme.textTheme.labelMedium,
            ),
            if (kind == 'request' && mine) ...[
              const SizedBox(height: 8),
              StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: _ownerOffers,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return const Text('Offers are unavailable.');
                  }
                  final count = snapshot.data?.size;
                  return Text(count == null
                      ? 'Loading offers…'
                      : '$count ${count == 1 ? 'offer' : 'offers'} to help');
                },
              ),
              if (open)
                TextButton(
                  onPressed: _saving || widget.request.metadata.hasPendingWrites
                      ? null
                      : () => _save(
                            () => widget.request.reference
                                .update({'status': 'closed'}),
                          ),
                  child: const Text('Close request'),
                ),
            ] else if (kind == 'request')
              StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                stream: _offerState,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return const Text('Your offer status is unavailable.');
                  }
                  final offer = snapshot.data;
                  if (offer == null) return const SizedBox.shrink();
                  if (!open && !offer.exists) return const SizedBox.shrink();
                  final pending = _saving || offer.metadata.hasPendingWrites;
                  return TextButton(
                    onPressed: pending
                        ? null
                        : () => _save(offer.exists
                            ? _myOffer.delete
                            : () => _myOffer.set(
                                {'createdAt': FieldValue.serverTimestamp()})),
                    child: Text(pending
                        ? 'Syncing offer…'
                        : offer.exists
                            ? 'Withdraw offer'
                            : 'I can help'),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}
