import 'package:flutter/material.dart';

import '../../api/models.dart';
import '../../ui/app_scope.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';

/// Device checks and penalties: the form while the event is open, and what has been recorded.
class ChecksSection extends StatefulWidget {
  const ChecksSection({super.key, required this.id, required this.event, required this.reload});
  final String id;
  final OfficialTournament event;
  final Future<void> Function() reload;
  @override
  State<ChecksSection> createState() => _ChecksSectionState();
}

class _ChecksSectionState extends State<ChecksSection> {
  final _note = TextEditingController();
  int? _player;
  int _round = 1;
  int _kind = 1;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _record() async {
    final note = _note.text.trim();
    // Only a clear device check may go without a note.
    if (_player == null || (_kind != 1 && note.isEmpty)) {
      context.notify('${context.t('player')}, ${context.t('checkNote')}: ${context.t('required')}');
      return;
    }
    await context.api.post('/api/v1/me/arbiter/events/${widget.id}/checks', {
      'bcfNumber': _player,
      'round': _round,
      'kind': _kind,
      'note': note.isEmpty ? null : note,
    });
    if (!mounted) return;
    setState(() => _player = null);
    _note.clear();
    context.notify(context.t('checkRecorded'));
    await widget.reload();
  }

  @override
  Widget build(BuildContext context) {
    final event = widget.event;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Section(context.t('checks')),
        if (event.status == 'Published') ...[
          DropdownButtonFormField<int>(
            key: ValueKey('check-player-${_player == null}'),
            value: _player,
            isExpanded: true,
            decoration: InputDecoration(labelText: context.t('player')),
            items: [
              for (final e in event.entries)
                if (e.bcfNumber != null)
                  DropdownMenuItem(
                    value: e.bcfNumber,
                    child: Text('${e.nameEn} · ${e.bcfNumber}', overflow: TextOverflow.ellipsis),
                  ),
            ],
            onChanged: (v) => _player = v,
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<int>(
            value: _round,
            decoration: InputDecoration(labelText: context.t('round')),
            items: [
              for (var r = 1; r <= event.rounds; r++) DropdownMenuItem(value: r, child: Text(context.number(r))),
            ],
            onChanged: (v) => _round = v ?? 1,
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<int>(
            value: _kind,
            isExpanded: true,
            decoration: InputDecoration(labelText: context.t('checkKind')),
            items: [
              for (final (i, name) in checkKinds.indexed)
                DropdownMenuItem(value: i + 1, child: Text(context.t('check.$name'))),
            ],
            onChanged: (v) => _kind = v ?? 1,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _note,
            maxLength: 500,
            maxLines: 3,
            minLines: 1,
            decoration: InputDecoration(labelText: context.t('checkNote')),
          ),
          ActionButton(label: context.t('recordCheck'), action: _record),
        ],
        if (event.checks.isEmpty) const Empty(),
        for (final c in event.checks)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('${c.nameEn} · ${context.t('check.${c.kind}')}'),
            subtitle: Text(
              '${context.t('round')} ${context.number(c.round)}${c.note == null ? '' : ' · ${c.note}'}',
              style: const TextStyle(color: Bcf.muted),
            ),
          ),
      ],
    );
  }
}
