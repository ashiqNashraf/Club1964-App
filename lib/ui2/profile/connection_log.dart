// connection_log.dart — when the band connected, dropped and came back, in
// plain words, so "it disconnects by itself" can be seen rather than guessed.

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../l10n/app_localizations.dart';
import '../../sync/file_log.dart';
import '../screens/today_cards.dart' show metricDisc;
import '../ui2.dart';
import 'devices.dart' show formatDayTime;

class ConnectionLogScreen extends StatefulWidget {
  const ConnectionLogScreen({super.key});

  @override
  State<ConnectionLogScreen> createState() => _ConnectionLogScreenState();
}

class _ConnectionLogScreenState extends State<ConnectionLogScreen> {
  final _events = FileLog.events();

  @override
  Widget build(BuildContext c) {
    final p = P.of(c);
    final l = AppLocalizations.of(c);
    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: S.x4),
            child: NavBar(l?.connLogTitle ?? 'Connection history'),
          ),
          Expanded(
            child: FutureBuilder<List<(DateTime, String)>>(
              future: _events,
              builder: (c, snap) {
                final ev = snap.data;
                if (ev == null) return const SizedBox.shrink();
                if (ev.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.all(S.x4),
                    child: StatusCard(
                      l?.connLogEmptyTitle ?? 'Nothing recorded yet',
                      l?.connLogEmptyBody ??
                          'Connects and drops of the band are listed here as '
                              'they happen.',
                      icon: LucideIcons.bluetooth,
                    ),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.all(S.x4),
                  itemCount: ev.length,
                  separatorBuilder: (_, _) => Divider(color: p.line, height: 1),
                  itemBuilder: (c, i) {
                    final (at, line) = ev[i];
                    final (icon, hue, title) = switch (linkEventOf(line)) {
                      LinkEvent.connected => (LucideIcons.bluetoothConnected,
                          C.green, l?.connLogConnected ?? 'Connected'),
                      LinkEvent.dropped => (LucideIcons.bluetoothOff, C.red,
                          l?.connLogDropped ?? 'Connection lost'),
                      LinkEvent.silent => (LucideIcons.timerOff, C.gold,
                          l?.connLogSilent ??
                              'No data for 2 minutes, reconnecting'),
                      _ => (LucideIcons.refreshCw, C.blue,
                          l?.connLogReconnecting ?? 'Reconnecting'),
                    };
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: S.x2),
                      child: Row(children: [
                        metricDisc(c, icon, hue),
                        const SizedBox(width: S.x3),
                        Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(title,
                                    style: F.body.copyWith(color: p.ink)),
                                Text(line,
                                    style: F.cap.copyWith(color: p.ink3)),
                              ]),
                        ),
                        const SizedBox(width: S.x2),
                        Text(formatDayTime(at, l),
                            style: F.cap.copyWith(color: p.ink2)),
                      ]),
                    );
                  },
                );
              },
            ),
          ),
        ]),
      ),
    );
  }
}
