import 'package:flutter/material.dart';

import '../../api/api_client.dart';
import '../../api/models.dart';
import '../../ui/app_scope.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import 'scan_screen.dart';

/// Marks one entry present or absent. Payment is not the arbiter's to touch.
Future<void> setCheckedIn(ApiClient api, String tournamentId, String entryId, bool present) async {
  await api.post('/api/v1/me/arbiter/events/$tournamentId/entries/$entryId/check-in', {'present': present});
}

class CheckInTab extends StatefulWidget {
  const CheckInTab({super.key, required this.id, required this.event, required this.reload});
  final String id;
  final OfficialTournament event;
  final Future<void> Function() reload;
  @override
  State<CheckInTab> createState() => _CheckInTabState();
}

class _CheckInTabState extends State<CheckInTab> with AutomaticKeepAliveClientMixin {
  String _search = '';
  final _busy = <String>{};

  @override
  bool get wantKeepAlive => true;

  Future<void> _toggle(Entry entry, bool present) async {
    setState(() => _busy.add(entry.id));
    try {
      await setCheckedIn(context.api, widget.id, entry.id, present);
      await widget.reload();
    } catch (e) {
      if (mounted) context.notify(context.problem(e));
    } finally {
      if (mounted) setState(() => _busy.remove(entry.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final allowed = widget.event.status == 'Published';
    final playing = widget.event.playing;
    final present = playing.where((e) => e.checkedIn).length;
    final query = _search.toLowerCase();
    final shown = [
      for (final e in playing)
        if (e.nameEn.toLowerCase().contains(query) || '${e.bcfNumber}'.contains(query)) e,
    ];
    return RefreshIndicator(
      onRefresh: widget.reload,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${context.t('present')}: ${context.number(present)} / ${context.number(playing.length)}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              if (allowed)
                FilledButton.icon(
                  icon: const Icon(Icons.qr_code_scanner),
                  label: Text(context.t('scan')),
                  onPressed: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute<void>(builder: (_) => ScanScreen(tournamentId: widget.id)),
                    );
                    await widget.reload();
                  },
                ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            decoration: InputDecoration(
              labelText: context.t('findPlayer'),
              prefixIcon: const Icon(Icons.search),
            ),
            onChanged: (v) => setState(() => _search = v.trim()),
          ),
          const SizedBox(height: 8),
          if (shown.isEmpty) const Empty(),
          for (final e in shown)
            SwitchListTile(
              value: e.checkedIn,
              onChanged: allowed && !_busy.contains(e.id) ? (v) => _toggle(e, v) : null,
              title: Text(e.nameEn),
              subtitle: Text('${context.t('bcfId')} ${e.bcfNumber ?? '–'}'),
              secondary: Icon(
                e.checkedIn ? Icons.check_circle : Icons.radio_button_unchecked,
                color: e.checkedIn ? Bcf.success : Bcf.muted,
              ),
            ),
        ],
      ),
    );
  }
}
