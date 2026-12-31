import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'app_scope.dart';
import 'theme.dart';

/// Loads something, shows the failure with a retry, and refreshes on pull.
class AsyncView<T> extends StatefulWidget {
  const AsyncView({super.key, required this.load, required this.builder});
  final Future<T> Function() load;

  /// Returns the children of a scrolling list.
  final List<Widget> Function(BuildContext context, T data, Future<void> Function() reload) builder;

  @override
  State<AsyncView<T>> createState() => _AsyncViewState<T>();
}

class _AsyncViewState<T> extends State<AsyncView<T>> {
  T? _data;
  Object? _error;
  bool _loading = true;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _reload());
  }

  Future<void> _reload() async {
    if (!mounted) return;
    final request = ++_request;
    setState(() => _loading = true);
    try {
      final data = await widget.load();
      if (!mounted || request != _request) return;
      setState(() {
        _data = data;
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || request != _request) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    if (data == null) {
      if (_loading) return const Center(child: CircularProgressIndicator());
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(context.problem(_error!), textAlign: TextAlign.center),
              const SizedBox(height: 12),
              OutlinedButton(onPressed: _reload, child: Text(context.t('retry'))),
            ],
          ),
        ),
      );
    }
    return Column(
      children: [
        if (_loading) const LinearProgressIndicator(minHeight: 2),
        if (_error != null && !_loading) Banner2(context.problem(_error!)),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _reload,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: widget.builder(context, data, _reload),
            ),
          ),
        ),
      ],
    );
  }
}

/// A button that cannot be pressed twice and reports what went wrong.
class ActionButton extends StatefulWidget {
  const ActionButton({
    super.key,
    required this.label,
    required this.action,
    this.outlined = false,
    this.icon,
  });
  final String label;
  final Future<void> Function() action;
  final bool outlined;
  final IconData? icon;

  @override
  State<ActionButton> createState() => _ActionButtonState();
}

class _ActionButtonState extends State<ActionButton> {
  bool _busy = false;

  Future<void> _run() async {
    setState(() => _busy = true);
    try {
      await widget.action();
    } catch (e) {
      if (mounted) context.notify(context.problem(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final child =
        _busy
            ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
            : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.icon != null) ...[Icon(widget.icon, size: 20), const SizedBox(width: 8)],
                Flexible(child: Text(widget.label, textAlign: TextAlign.center)),
              ],
            );
    return widget.outlined
        ? OutlinedButton(onPressed: _busy ? null : _run, child: child)
        : FilledButton(onPressed: _busy ? null : _run, child: child);
  }
}

class Logo extends StatelessWidget {
  const Logo({super.key, this.size = 40});
  final double size;
  @override
  Widget build(BuildContext context) =>
      SvgPicture.asset('assets/logo.svg', width: size, height: size, semanticsLabel: 'BCF');
}

/// A narrow coloured notice.
class Banner2 extends StatelessWidget {
  const Banner2(this.text, {super.key, this.color = Bcf.warning});
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    color: color.withValues(alpha: 0.1),
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    child: Text(text, style: TextStyle(color: color)),
  );
}

class Section extends StatelessWidget {
  const Section(this.title, {super.key});
  final String title;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 8),
    child: Text(
      title,
      style: Theme.of(context).textTheme.titleMedium?.copyWith(color: Bcf.deep, fontWeight: FontWeight.w700),
    ),
  );
}

class StatusChip extends StatelessWidget {
  const StatusChip(this.label, {super.key, this.color = Bcf.muted});
  final String label;
  final Color color;

  static Color colorFor(String status) => switch (status) {
    'Active' || 'Published' || 'Verified' => Bcf.success,
    'Pending' || 'Upcoming' || 'Submitted' => Bcf.warning,
    'Expired' || 'Rejected' || 'Cancelled' || 'Suspended' => Bcf.danger,
    _ => Bcf.muted,
  };

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: Bcf.radius),
    child: Text(label, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600)),
  );
}

class Empty extends StatelessWidget {
  const Empty([this.text, this.padding = 24, Key? key]) : super(key: key);
  final String? text;
  final double padding;
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.all(padding),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // A whole empty screen gets a picture; a line inside a screen does not.
        if (padding >= 24) ...[
          const Icon(Icons.inbox_outlined, size: 48, color: Bcf.line),
          const SizedBox(height: 8),
        ],
        Text(
          text ?? context.t('noData'),
          textAlign: TextAlign.center,
          style: const TextStyle(color: Bcf.muted),
        ),
      ],
    ),
  );
}

/// Label on the left, value on the right.
class Fact extends StatelessWidget {
  const Fact(this.label, this.value, {super.key});
  final String label;
  final String? value;
  @override
  Widget build(BuildContext context) =>
      value == null || value!.isEmpty
          ? const SizedBox.shrink()
          : Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 120, child: Text(label, style: const TextStyle(color: Bcf.muted))),
                Expanded(child: Text(value!)),
              ],
            ),
          );
}

Future<bool> confirm(BuildContext context, String question, {String? yes}) async =>
    await showDialog<bool>(
      context: context,
      builder:
          (dialog) => AlertDialog(
            content: Text(question),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialog, false), child: Text(context.t('cancel'))),
              FilledButton(
                onPressed: () => Navigator.pop(dialog, true),
                child: Text(yes ?? context.t('confirm')),
              ),
            ],
          ),
    ) ??
    false;

/// The payment method and transaction number, shared by entry fees and membership.
class PaymentFields extends StatelessWidget {
  const PaymentFields({super.key, required this.method, required this.onMethod, required this.reference});
  final int method;
  final ValueChanged<int> onMethod;
  final TextEditingController reference;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      DropdownButtonFormField<int>(
        value: method,
        decoration: InputDecoration(labelText: context.t('method')),
        items: [
          for (final (i, name) in const ['Cash', 'bKash', 'Nagad', 'Rocket', 'Bank'].indexed)
            DropdownMenuItem(value: i + 1, child: Text(name)),
        ],
        onChanged: (v) => onMethod(v!),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: reference,
        maxLength: 100,
        decoration: InputDecoration(labelText: context.t('reference')),
      ),
    ],
  );
}
