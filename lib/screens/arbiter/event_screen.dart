import 'package:flutter/material.dart';

import '../../api/models.dart';
import '../../ui/app_scope.dart';
import '../../ui/widgets.dart';
import 'check_in_tab.dart';
import 'incident_tab.dart';
import 'results_tab.dart';

/// One tournament as its arbiter works it.
class EventScreen extends StatefulWidget {
  const EventScreen(this.id, {super.key});
  final String id;
  @override
  State<EventScreen> createState() => _EventScreenState();
}

class _EventScreenState extends State<EventScreen> {
  OfficialTournament? _event;
  Object? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    if (!mounted) return;
    try {
      final event = await loadEvent(context, widget.id);
      if (mounted) {
        setState(() {
          _event = event;
          _error = null;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e);
      if (_event != null) context.notify(context.problem(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final event = _event;
    if (event == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child:
              _error == null
                  ? const CircularProgressIndicator()
                  : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Empty(context.problem(_error!)),
                      OutlinedButton(onPressed: _load, child: Text(context.t('retry'))),
                    ],
                  ),
        ),
      );
    }
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text(context.pick(event.nameEn, event.nameBn), overflow: TextOverflow.ellipsis),
          bottom: TabBar(
            tabs: [
              Tab(text: context.t('checkIn')),
              Tab(text: context.t('resultsTab')),
              Tab(text: context.t('incident')),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            CheckInTab(id: widget.id, event: event, reload: _load),
            ResultsTab(id: widget.id, event: event),
            IncidentTab(id: widget.id, event: event, reload: _load),
          ],
        ),
      ),
    );
  }
}

Future<OfficialTournament> loadEvent(BuildContext context, String id) async =>
    OfficialTournament.fromJson(await context.api.get('/api/v1/me/arbiter/events/$id') as Json);
