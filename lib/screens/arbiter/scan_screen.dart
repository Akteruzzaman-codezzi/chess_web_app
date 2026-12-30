import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../api/api_client.dart';
import '../../api/models.dart';
import '../../logic.dart';
import '../../ui/app_scope.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import 'check_in_tab.dart';
import 'event_screen.dart';

typedef ScanOutcome = ({Json? card, Entry? entry, String? problem});

/// Looks a scanned code up and finds the matching entry.
Future<ScanOutcome> resolveScan(BuildContext context, String tournamentId, String scanned) async {
  final token = cardTokenFrom(scanned);
  if (token == null) return (card: null, entry: null, problem: context.t('notACard'));
  final api = context.api;
  final unknown = context.t('unknownCard'), notEntered = context.t('notEntered');
  final event = loadEvent(context, tournamentId);
  // Attached now, so a failure is not reported as unhandled while the card is read.
  event.ignore();
  final Json card;
  try {
    card = await api.send('GET', '/api/v1/public/membership/cards/$token', auth: false) as Json;
  } on ApiException catch (e) {
    if (e.status != 404) rethrow;
    return (card: null, entry: null, problem: unknown);
  }
  final entry = (await event).playing.where((e) => e.bcfNumber == card['bcfNumber']).firstOrNull;
  return (card: card, entry: entry, problem: entry == null ? notEntered : null);
}

/// Reads player cards one after another with the camera.
class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key, required this.tournamentId});
  final String tournamentId;
  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  final _camera = MobileScannerController(formats: const [BarcodeFormat.qrCode]);
  bool _handling = false;

  @override
  void dispose() {
    _camera.dispose();
    super.dispose();
  }

  Future<void> _scanned(BarcodeCapture capture) async {
    final value = capture.barcodes.firstOrNull?.rawValue;
    if (_handling || value == null) return;
    _handling = true;
    try {
      final outcome = await resolveScan(context, widget.tournamentId, value);
      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (_) => ScanResultSheet(tournamentId: widget.tournamentId, outcome: outcome),
      );
    } catch (e) {
      if (mounted) {
        context.notify(context.problem(e));
        // The same code stays in view, so wait before reading it again.
        await Future<void>.delayed(const Duration(seconds: 3));
      }
    } finally {
      _handling = false;
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.t('scan'))),
    body: Column(
      children: [
        Expanded(
          child: MobileScanner(
            controller: _camera,
            onDetect: _scanned,
            errorBuilder: (context, error, child) => Center(child: Empty(context.t('cameraError'))),
          ),
        ),
        Padding(padding: const EdgeInsets.all(16), child: Text(context.t('scanHelp'))),
      ],
    ),
  );
}

class ScanResultSheet extends StatelessWidget {
  const ScanResultSheet({super.key, required this.tournamentId, required this.outcome});
  final String tournamentId;
  final ScanOutcome outcome;

  @override
  Widget build(BuildContext context) {
    final (:card, :entry, :problem) = outcome;
    final status = card?['status'] as String?;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (card != null) ...[
              Text(
                context.pick(card['nameEn'] as String?, card['nameBn'] as String?),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              Text('${context.t('bcfId')} ${card['bcfNumber']}'),
              const SizedBox(height: 8),
              Wrap(children: [StatusChip(context.t('status.$status'), color: StatusChip.colorFor(status!))]),
              if (status != 'Active') Banner2(context.t('cardNotActive'), color: Bcf.danger),
            ],
            if (problem != null) Banner2(problem, color: Bcf.danger),
            const SizedBox(height: 16),
            if (entry != null && entry.checkedIn) Banner2(context.t('alreadyCheckedIn'), color: Bcf.success),
            if (entry != null && !entry.checkedIn)
              ActionButton(
                label: context.t('markPresent'),
                icon: Icons.check,
                action: () async {
                  await setCheckedIn(context.api, tournamentId, entry.id, true);
                  if (!context.mounted) return;
                  context.notify(context.t('checkedIn'));
                  Navigator.pop(context);
                },
              ),
            const SizedBox(height: 8),
            OutlinedButton(onPressed: () => Navigator.pop(context), child: Text(context.t('cancel'))),
          ],
        ),
      ),
    );
  }
}
