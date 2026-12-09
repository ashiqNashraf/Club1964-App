// The band, at the top of Today: which band, whether it is connected and on
// the wrist, how far its data reaches, and its battery — coloured by how much
// is left, with the forecaster's "about N days left" when it has one.
//
// Everything here reads state that already exists (AppState.device, the
// battery samples devices.dart forecasts from). Nothing is estimated that the
// device page does not already estimate, and an abstaining forecast prints
// nothing rather than a made-up deadline.
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../data/db.dart' show LocalDb;
import '../../l10n/app_localizations.dart';
import '../../notify/battery_forecast.dart';
import '../../state/app_state.dart';
import '../profile/devices.dart' show MyDevices, batteryTimeLeft;
import '../profile/profile.dart' show goto;
import '../ui2.dart';
import 'home_screen.dart'
    show bandRecordTimeUnknownOf, lastDataAtOf, syncedThroughLabel, syncingNowOf;

/// What the card shows, pulled out of AppState in one `select` so the card
/// rebuilds when one of these changes and not on every heartbeat.
@immutable
class BandSnapshot {
  final bool paired;
  final String? name;
  final String? generation;
  final String connection;
  final bool? wristOn;
  final double? batteryPct;
  final bool? charging;

  const BandSnapshot({
    required this.paired,
    this.name,
    this.generation,
    this.connection = 'disconnected',
    this.wristOn,
    this.batteryPct,
    this.charging,
  });

  @override
  bool operator ==(Object other) =>
      other is BandSnapshot &&
      other.paired == paired &&
      other.name == name &&
      other.generation == generation &&
      other.connection == connection &&
      other.wristOn == wristOn &&
      other.batteryPct == batteryPct &&
      other.charging == charging;

  @override
  int get hashCode => Object.hash(
      paired, name, generation, connection, wristOn, batteryPct, charging);
}

BandSnapshot? bandSnapshotOf(BuildContext c) {
  try {
    return c.select<AppState, BandSnapshot>((a) => BandSnapshot(
          paired: a.isPaired,
          name: a.device.strapName,
          generation: a.device.generation,
          connection: a.device.connection,
          wristOn: a.device.wristOn,
          batteryPct: a.device.batteryPct,
          charging: a.device.charging,
        ));
  } catch (_) {
    // No AppState above (a golden): the card still draws, as "no band".
    return null;
  }
}

/// The band's battery bands, as the owner asked for them: green above half,
/// gold from a fifth to a half, red below a fifth, blue on the charger.
Color batteryHue(double pct, bool charging) {
  if (charging) return C.blue;
  if (pct < 20) return C.red;
  if (pct <= 50) return C.gold;
  return C.green;
}

/// "WHOOP 4.0" from the generation the link reported, else the strap's own
/// advertised name, else nothing.
String? bandModelName(BandSnapshot s) => switch (s.generation) {
      'gen4' => 'WHOOP 4.0',
      'gen5' => 'WHOOP 5.0',
      _ => null,
    };

class BandStatusCard extends StatefulWidget {
  /// The `YYYY-MM-DD` Today is showing, for the synced-through line.
  final String? todayId;

  /// Golden/test seam: render this instead of reading AppState.
  final BandSnapshot? snapshot;

  const BandStatusCard({super.key, this.todayId, this.snapshot});

  @override
  State<BandStatusCard> createState() => _BandStatusCardState();
}

class _BandStatusCardState extends State<BandStatusCard> {
  BatteryForecast? _forecast;

  @override
  void initState() {
    super.initState();
    if (widget.snapshot != null) return;
    // Only with a paired band and an AppState above: a golden or a first run
    // has no battery history to forecast from, and must not touch the DB.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      try {
        if (!context.read<AppState>().isPaired) return;
      } catch (_) {
        return;
      }
      _loadForecast();
    });
  }

  Future<void> _loadForecast() async {
    try {
      final rows = await LocalDb.recentBandBatterySamples(limit: 400);
      final now = DateTime.now();
      final f = const BatteryForecaster().forecast(
        samples: [
          for (final r in rows)
            if (r['battery_pct'] != null && r['ts'] != null)
              BatterySample(
                tsSec: (r['ts'] as num).toInt(),
                pct: (r['battery_pct'] as num).toDouble(),
                charging: (r['charging'] as num?)?.toInt() == 1,
              ),
        ],
        now: now,
        wakeAt: now,
      );
      if (mounted) setState(() => _forecast = f);
    } catch (_) {
      // A projection is a nicety; the card's job is the band's state.
    }
  }

  @override
  Widget build(BuildContext c) {
    final p = P.of(c);
    final l = AppLocalizations.of(c);
    final s = widget.snapshot ??
        bandSnapshotOf(c) ??
        const BandSnapshot(paired: false);
    final syncing = widget.snapshot == null && syncingNowOf(c);

    final (statusWord, statusHue) = !s.paired
        ? (l?.homeBandNotPaired ?? 'No band paired', C.n500)
        : syncing
            ? (l?.homeBandSyncing ?? 'Syncing', C.gold)
            : switch (s.connection) {
                'connected' => (l?.homeBandConnected ?? 'Connected', C.green),
                'connecting' ||
                'scanning' =>
                  (l?.homeBandConnecting ?? 'Connecting', C.gold),
                _ => (l?.homeBandOffline ?? 'Not connected', C.n500),
              };

    final title = [
      ?(bandModelName(s) ?? s.name),
      statusWord,
    ].join(' · ');

    final synced = syncedThroughLabel(
        widget.snapshot == null ? lastDataAtOf(c) : null,
        widget.todayId,
        l,
        widget.snapshot == null && bandRecordTimeUnknownOf(c));
    final sub = [
      synced,
      if (s.wristOn == true) l?.homeBandOnWrist ?? 'On wrist',
      if (s.wristOn == false && s.charging != true)
        l?.homeBandOffWrist ?? 'Off wrist',
    ].join(' · ');

    final pct = s.batteryPct;
    final charging = s.charging ?? false;
    Widget? battery;
    if (pct != null) {
      final hue = p.on(batteryHue(pct, charging));
      final note = charging
          ? (l?.homeBandCharging ?? 'Charging')
          : pct < 20
              ? (l?.homeBandChargeNow ?? 'Charge now')
              : batteryTimeLeft(_forecast, l);
      battery = Column(
        key: const ValueKey('band-battery'),
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(
                charging
                    ? LucideIcons.batteryCharging
                    : pct < 20
                        ? LucideIcons.batteryLow
                        : pct <= 50
                            ? LucideIcons.batteryMedium
                            : LucideIcons.batteryFull,
                size: 18,
                color: hue),
            const SizedBox(width: S.x1),
            Text('${pct.round()}%',
                style: F.head.copyWith(color: hue)),
          ]),
          if (note != null)
            Text(note,
                textAlign: TextAlign.end,
                style: F.cap.copyWith(color: p.ink3)),
        ],
      );
    }

    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
                color: p.on(statusHue), shape: BoxShape.circle),
          ),
          const SizedBox(width: S.x2),
          Flexible(
            child: Text(title,
                style: F.body
                    .copyWith(color: p.ink, fontWeight: FontWeight.w600)),
          ),
        ]),
        const SizedBox(height: 2),
        Text(sub, style: F.cap.copyWith(color: p.ink3)),
      ],
    );

    // At accessibility sizes the two halves stack instead of squeezing.
    final big = MediaQuery.textScalerOf(c).scale(16) / 16 >= 1.6;
    return Surface(
        key: const ValueKey('band-status-card'),
        semanticLabel: l?.homeBandOpenDetails ?? 'Band details',
        onTap: () => goto(c, const MyDevices()),
        child: big || battery == null
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  info,
                  if (battery != null) ...[
                    const SizedBox(height: S.x2),
                    Align(alignment: Alignment.centerLeft, child: battery),
                  ],
                ],
              )
            : Row(children: [
                Expanded(child: info),
                const SizedBox(width: S.x3),
                battery,
              ]),
    );
  }
}
