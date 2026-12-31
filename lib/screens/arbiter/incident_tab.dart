import 'package:flutter/material.dart';

import '../../api/models.dart';
import '../../ui/app_scope.dart';
import '../../ui/widgets.dart';
import 'checks_section.dart';

class IncidentTab extends StatefulWidget {
  const IncidentTab({super.key, required this.id, required this.event, required this.reload});
  final String id;
  final OfficialTournament event;
  final Future<void> Function() reload;
  @override
  State<IncidentTab> createState() => _IncidentTabState();
}

class _IncidentTabState extends State<IncidentTab> with AutomaticKeepAliveClientMixin {
  final _description = TextEditingController();
  int? _player;
  DateTime _day = DateTime.now();

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  Future<void> _report() async {
    if (_player == null || _description.text.trim().isEmpty) {
      context.notify('${context.t('player')}, ${context.t('description')}: ${context.t('required')}');
      return;
    }
    await context.api.post('/api/v1/me/arbiter/events/${widget.id}/incidents', {
      'bcfNumber': _player,
      'occurredOn': _day.toIso8601String().substring(0, 10),
      'description': _description.text.trim(),
    });
    if (!mounted) return;
    setState(() => _player = null);
    _description.clear();
    context.notify(context.t('reported'));
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        DropdownButtonFormField<int>(
          key: ValueKey(_player == null),
          value: _player,
          isExpanded: true,
          decoration: InputDecoration(labelText: context.t('player')),
          items: [
            for (final e in widget.event.entries)
              if (e.bcfNumber != null)
                DropdownMenuItem(
                  value: e.bcfNumber,
                  child: Text('${e.nameEn} · ${e.bcfNumber}', overflow: TextOverflow.ellipsis),
                ),
          ],
          onChanged: (v) => _player = v,
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          icon: const Icon(Icons.calendar_today, size: 18),
          label: Text('${context.t('incidentDate')}: ${context.day(_day)}'),
          onPressed: () async {
            final now = DateTime.now();
            final chosen = await showDatePicker(
              context: context,
              initialDate: _day,
              firstDate: DateTime(now.year - 1),
              lastDate: now,
            );
            if (chosen != null) setState(() => _day = chosen);
          },
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _description,
          minLines: 4,
          maxLines: 8,
          maxLength: 2000,
          decoration: InputDecoration(labelText: context.t('description')),
        ),
        ActionButton(label: context.t('report'), action: _report),
        const Divider(height: 32),
        ChecksSection(id: widget.id, event: widget.event, reload: widget.reload),
      ],
    );
  }
}
