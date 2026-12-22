// Full-screen "Genie is working" view with real progress stages, graceful
// errors and alternative routes when a video has no recipe (F2.4, NF4).

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

import '../../core/theme.dart';
import '../../services/genie_service.dart';
import '../../widgets/components.dart';
import '../../widgets/glass.dart';

class ProcessingFallback {
  const ProcessingFallback(this.label, this.icon, this.run);
  final String label;
  final IconData icon;
  final void Function(BuildContext context) run;
}

class ProcessingScreen<R> extends StatefulWidget {
  const ProcessingScreen({
    super.key,
    required this.title,
    required this.stages,
    required this.task,
    required this.onDone,
    this.subtitle,
    this.icon,
    this.emoji,
    this.preview,
    this.fallbacks = const [],
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final String? emoji;
  final Widget? preview;
  final List<String> stages;
  final Future<R> Function(ProgressCallback progress) task;
  final void Function(BuildContext context, R result) onDone;
  final List<ProcessingFallback> fallbacks;

  @override
  State<ProcessingScreen<R>> createState() => _ProcessingScreenState<R>();
}

class _ProcessingScreenState<R> extends State<ProcessingScreen<R>> {
  int _stage = 0;
  GenieException? _error;
  bool _cancelled = false;
  final _started = DateTime.now();

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    setState(() {
      _error = null;
      _stage = 0;
    });
    try {
      final r = await widget.task((s) {
        if (mounted && s > _stage) {
          HapticFeedback.selectionClick();
          setState(() => _stage = s.clamp(0, widget.stages.length));
        }
      });
      if (!mounted || _cancelled) return;
      setState(() => _stage = widget.stages.length);
      HapticFeedback.mediumImpact();
      // Let the final tick land before moving on.
      final elapsed = DateTime.now().difference(_started);
      if (elapsed < const Duration(milliseconds: 900)) {
        await Future<void>.delayed(const Duration(milliseconds: 900) - elapsed);
      } else {
        await Future<void>.delayed(const Duration(milliseconds: 280));
      }
      if (mounted && !_cancelled) widget.onDone(context, r);
    } on GenieException catch (e) {
      if (!mounted) return;
      HapticFeedback.heavyImpact();
      setState(() => _error = e);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = const GenieException('Something went wrong', 'Please try again in a moment.'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return CupertinoPageScaffold(
      child: Stack(
        children: [
          const Positioned.fill(child: AmbientBackground(intensity: 1.2)),
          SafeArea(
            child: Column(
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
                    child: GlassIconButton(
                      icon: CupertinoIcons.xmark,
                      semanticLabel: 'Cancel',
                      onTap: () {
                        _cancelled = true;
                        Navigator.of(context).pop();
                      },
                    ),
                  ),
                ),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    child: _error == null ? _working(p) : _failed(p, _error!),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _working(Palette p) {
    return ListView(
      key: const ValueKey('working'),
      padding: const EdgeInsets.symmetric(horizontal: 28),
      children: [
        const SizedBox(height: 24),
        Center(
          child: widget.preview != null
              ? SizedBox(
                  width: 200,
                  height: 200,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      const GenieOrb(size: 150, active: true),
                      ClipRRect(borderRadius: BorderRadius.circular(32), child: SizedBox(width: 140, height: 140, child: widget.preview)),
                    ],
                  ),
                )
              : widget.emoji != null
                  ? SizedBox(
                      width: 200,
                      height: 200,
                      child: Stack(alignment: Alignment.center, children: [
                        const GenieOrb(size: 140, active: true),
                        Text(widget.emoji!, style: const TextStyle(fontSize: 64)),
                      ]),
                    )
                  : const GenieOrb(size: 140, active: true),
        ),
        const SizedBox(height: 18),
        Text(widget.title, textAlign: TextAlign.center, style: T.title1),
        if (widget.subtitle != null) ...[
          const SizedBox(height: 6),
          Text(
            widget.subtitle!,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: T.callout.copyWith(color: p.secondary),
          ),
        ],
        const SizedBox(height: 32),
        Glass(
          radius: 22,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
          child: Column(
            children: [
              for (var i = 0; i < widget.stages.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 26,
                        height: 26,
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 250),
                          transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
                          child: i < _stage
                              ? Container(
                                  key: const ValueKey('done'),
                                  decoration: const BoxDecoration(shape: BoxShape.circle, gradient: Brand.genie),
                                  child: const Icon(CupertinoIcons.checkmark, size: 15, color: CupertinoColors.white),
                                )
                              : i == _stage
                                  ? const CupertinoActivityIndicator(key: ValueKey('busy'))
                                  : Container(
                                      key: const ValueKey('todo'),
                                      decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: p.fillStrong, width: 2)),
                                    ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: AnimatedDefaultTextStyle(
                          duration: const Duration(milliseconds: 250),
                          style: T.callout.copyWith(
                            color: i <= _stage ? p.label : p.tertiary,
                            fontWeight: i == _stage ? FontWeight.w600 : FontWeight.w400,
                          ),
                          child: Text(widget.stages[i]),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'Genie uses AI and can make mistakes. Always check ingredient labels.',
          textAlign: TextAlign.center,
          style: T.footnote.copyWith(color: p.tertiary),
        ),
      ],
    );
  }

  Widget _failed(Palette p, GenieException e) {
    return ListView(
      key: const ValueKey('failed'),
      padding: const EdgeInsets.symmetric(horizontal: 28),
      children: [
        const SizedBox(height: 60),
        Center(
          child: Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(shape: BoxShape.circle, color: p.fill),
            child: Icon(CupertinoIcons.exclamationmark_bubble, size: 40, color: p.secondary),
          ),
        ),
        const SizedBox(height: 22),
        Text(e.title, textAlign: TextAlign.center, style: T.title2),
        const SizedBox(height: 8),
        Text(e.message, textAlign: TextAlign.center, style: T.callout.copyWith(color: p.secondary)),
        const SizedBox(height: 32),
        if (e.canRetry) ...[
          GenieButton(label: 'Try again', icon: CupertinoIcons.arrow_clockwise, onTap: _run),
          const SizedBox(height: 10),
        ],
        for (final f in widget.fallbacks) ...[
          SoftButton(label: f.label, icon: f.icon, onTap: () => f.run(context)),
          const SizedBox(height: 10),
        ],
        CupertinoButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text('Close', style: T.headline.copyWith(color: p.secondary)),
        ),
      ],
    );
  }
}
