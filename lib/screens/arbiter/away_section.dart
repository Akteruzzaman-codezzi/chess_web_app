import 'package:flutter/material.dart';

import '../../api/models.dart';
import '../../ui/app_scope.dart';
import '../../ui/widgets.dart';

/// Days this arbiter cannot be appointed.
class AwaySection extends StatefulWidget {
  const AwaySection({super.key});
  @override
  State<AwaySection> createState() => _AwaySectionState();
}

class _AwaySectionState extends State<AwaySection> {
  static const _path = '/api/v1/me/arbiter/unavailability';
  List<Json>? _periods;
  Object? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    if (!mounted) return;
    try {
      final periods = (await context.api.get(_path) as List).cast<Json>();
      if (mounted) {
        setState(() {
          _periods = periods;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _add() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final chosen = await showDateRangePicker(
      context: context,
      firstDate: today,
      lastDate: DateTime(today.year + 2),
    );
    if (chosen == null || !mounted) return;
    String iso(DateTime d) => d.toIso8601String().substring(0, 10);
    await context.api.post(_path, {'from': iso(chosen.start), 'to': iso(chosen.end)});
    await _load();
  }

  Future<void> _remove(String id) async {
    try {
      await context.api.delete('$_path/$id');
      await _load();
    } catch (e) {
      if (mounted) context.notify(context.problem(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final periods = _periods;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Section(context.t('away')),
        if (_error != null) ...[
          Text(context.problem(_error!)),
          OutlinedButton(onPressed: _load, child: Text(context.t('retry'))),
        ] else if (periods == null)
          const Center(child: CircularProgressIndicator())
        else ...[
          if (periods.isEmpty) const Empty(),
          for (final p in periods)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('${context.day(date(p['from']))} – ${context.day(date(p['to']))}'),
              subtitle: p['note'] == null ? null : Text(p['note'] as String),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline),
                tooltip: context.t('removeDays'),
                onPressed: () => _remove(p['id'] as String),
              ),
            ),
        ],
        ActionButton(label: context.t('addDays'), action: _add, outlined: true),
      ],
    );
  }
}
