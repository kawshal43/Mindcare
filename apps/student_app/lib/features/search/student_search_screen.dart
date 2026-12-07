import 'package:flutter/material.dart';
import 'package:mindcare_core/mindcare_core.dart';
import 'package:mindcare_data/mindcare_data.dart';

import '../resources/student_resources_screen.dart';
import '../support/student_support_screen.dart';

typedef _PublishedResource = ({
  String title,
  String description,
  String category,
  String link,
});

enum _SearchFilter { all, resources, counsellors }

class StudentSearchScreen extends StatefulWidget {
  const StudentSearchScreen({
    super.key,
    this.wellbeing,
    this.messaging,
    this.profile,
    this.focusSearch = true,
  });

  final StudentWellbeing? wellbeing;
  final MindCareMessaging? messaging;
  final UserProfile? profile;
  final bool focusSearch;

  @override
  State<StudentSearchScreen> createState() => _StudentSearchScreenState();
}

class _StudentSearchScreenState extends State<StudentSearchScreen> {
  final _search = TextEditingController();
  String _query = '';
  _SearchFilter _filter = _SearchFilter.all;
  Stream<List<_PublishedResource>>? _resources;
  Stream<List<CounsellorProfile>>? _counsellors;

  bool get _canSearch =>
      widget.profile?.isActive == true && widget.profile?.role == 'student';

  @override
  void initState() {
    super.initState();
    _connect();
  }

  @override
  void didUpdateWidget(covariant StudentSearchScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profile?.uid != widget.profile?.uid ||
        oldWidget.profile?.isActive != widget.profile?.isActive ||
        oldWidget.profile?.role != widget.profile?.role ||
        oldWidget.wellbeing != widget.wellbeing ||
        oldWidget.messaging != widget.messaging) {
      _search.clear();
      _query = '';
      _filter = _SearchFilter.all;
      _connect();
    }
  }

  void _connect() {
    _resources =
        _canSearch ? widget.wellbeing?.watchPublishedResources() : null;
    _counsellors = _canSearch ? widget.messaging?.watchCounsellors() : null;
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _matches(String text) => text.toLowerCase().contains(_query);

  Widget _status(String message, {VoidCallback? retry}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(message),
        if (retry != null)
          TextButton(onPressed: retry, child: const Text('Retry')),
      ]),
    );
  }

  Widget _resourceResults() {
    if (_resources == null) {
      return _status(
          'Published resources are unavailable. Reconnect and retry.',
          retry: widget.wellbeing == null
              ? null
              : () => setState(() =>
                  _resources = widget.wellbeing!.watchPublishedResources()));
    }
    return StreamBuilder<List<_PublishedResource>>(
      key: ValueKey('resources/${widget.profile?.uid}'),
      stream: _resources,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _status('Could not load published resources.',
              retry: () => setState(() =>
                  _resources = widget.wellbeing!.watchPublishedResources()));
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _status('Loading published resources...');
        }
        final resources = snapshot.data ?? [];
        final matches = resources
            .where((item) =>
                _matches('${item.title} ${item.description} ${item.category}'))
            .toList();
        if (matches.isEmpty) {
          return _status(resources.isEmpty
              ? 'No published resources yet.'
              : 'No resources match your search. Try another word.');
        }
        return Column(children: [
          for (final item in matches)
            Card(
              child: ListTile(
                title: Text(item.title),
                subtitle: Text('${item.category}\n${item.description}'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (context) => StudentResourcesScreen(
                    wellbeing: widget.wellbeing,
                    initialQuery: item.title,
                  ),
                )),
              ),
            ),
        ]);
      },
    );
  }

  Widget _counsellorResults() {
    if (_counsellors == null) {
      return _status('Counsellors are unavailable. Reconnect and retry.',
          retry: widget.messaging == null
              ? null
              : () => setState(
                  () => _counsellors = widget.messaging!.watchCounsellors()));
    }
    return StreamBuilder<List<CounsellorProfile>>(
      key: ValueKey('counsellors/${widget.profile?.uid}'),
      stream: _counsellors,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _status('Could not load counsellors.',
              retry: () => setState(
                  () => _counsellors = widget.messaging!.watchCounsellors()));
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _status('Loading counsellors...');
        }
        final counsellors = snapshot.data ?? [];
        final matches = counsellors
            .where((counsellor) => _matches(counsellor.displayName))
            .toList();
        if (matches.isEmpty) {
          return _status(counsellors.isEmpty
              ? 'No counsellors are listed right now.'
              : 'No counsellors match your search. Try another name.');
        }
        return Column(children: [
          for (final counsellor in matches)
            Card(
              child: ListTile(
                title: Text(counsellor.displayName),
                subtitle: Text(counsellor.isOnDuty ? 'On duty' : 'Off duty'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (context) => Scaffold(
                    appBar: AppBar(title: const Text('Counsellor support')),
                    body: StudentSupportScreen(
                      messaging: widget.messaging,
                      wellbeing: widget.wellbeing,
                      profile: widget.profile,
                      initialQuery: counsellor.displayName,
                    ),
                  ),
                )),
              ),
            ),
        ]);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF1F0EC),
      appBar: AppBar(title: const Text('Search support')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                TextField(
                  controller: _search,
                  autofocus: widget.focusSearch,
                  enabled: _canSearch,
                  maxLength: 256,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => FocusScope.of(context).unfocus(),
                  onChanged: (value) =>
                      setState(() => _query = value.trim().toLowerCase()),
                  decoration: const InputDecoration(
                    labelText: 'Search resources or counsellors',
                    prefixIcon: Icon(Icons.search),
                    counterText: '',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final filter in _SearchFilter.values)
                    ChoiceChip(
                      label: Text(switch (filter) {
                        _SearchFilter.all => 'All',
                        _SearchFilter.resources => 'Resources',
                        _SearchFilter.counsellors => 'Counsellors',
                      }),
                      selected: _filter == filter,
                      onSelected: (_) => setState(() => _filter = filter),
                    ),
                ]),
                const SizedBox(height: 16),
                if (!_canSearch)
                  _status('Sign in with an active student account to search.')
                else ...[
                  Offstage(
                    offstage: _filter == _SearchFilter.counsellors,
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Published resources',
                              style: Theme.of(context).textTheme.titleMedium),
                          _resourceResults(),
                        ]),
                  ),
                  Offstage(
                    offstage: _filter == _SearchFilter.resources,
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 16),
                          Text('Campus counsellors',
                              style: Theme.of(context).textTheme.titleMedium),
                          _counsellorResults(),
                        ]),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
