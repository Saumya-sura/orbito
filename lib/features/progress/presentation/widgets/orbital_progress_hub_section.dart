import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../../../core/services/focus_session_controller.dart';
import '../../../../core/services/web_focus_bridge.dart';
import '../../../../shared/widgets/calm_card.dart';
import '../../domain/models/progress_snapshot.dart';
import 'day_flow_energy_card.dart';
import 'goal_pace_burnup_card.dart';
import 'life_balance_radar_card.dart';
import 'momentum_curve_card.dart';
import 'orbit_rings_card.dart';
import 'planned_vs_completed_card.dart';
import 'progress_chart_theme.dart';
import 'year_in_pixels_card.dart';

/// Concept #7: All-in-One Orbital Progress Hub combining all 7 Progress Trackers.
/// Used both on DashboardScreen ("Home Screen") with a fast Deck/All toggle
/// and as the dedicated Progress Trackers tab in InsightsScreen.
class OrbitalProgressHubSection extends StatefulWidget {
  final ProgressSnapshot snapshot;
  final VoidCallback? onOpenFullInsights;
  final VoidCallback? onOpenGoals;
  final bool defaultExpandAll;
  final bool compactHeader;

  const OrbitalProgressHubSection({
    super.key,
    required this.snapshot,
    this.onOpenFullInsights,
    this.onOpenGoals,
    this.defaultExpandAll = false,
    this.compactHeader = false,
  });

  @override
  State<OrbitalProgressHubSection> createState() =>
      _OrbitalProgressHubSectionState();
}

class _OrbitalProgressHubSectionState extends State<OrbitalProgressHubSection> {
  int _activeIndex = 0; // 0: All/Deck selector in compact mode
  late bool _expandAll;

  static const List<String> _trackerLabels = [
    'All 7 Hub',
    '1. Momentum',
    '2. Radar',
    '3. Goal Pace',
    '4. Workload',
    '5. Day-Flow',
    '6. Orbit Rings',
    'Year Pixels',
  ];

  @override
  void initState() {
    super.initState();
    _expandAll = widget.defaultExpandAll;
    _syncIdleFaviconOrbit();
  }

  @override
  void didUpdateWidget(covariant OrbitalProgressHubSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncIdleFaviconOrbit();
  }

  void _syncIdleFaviconOrbit() {
    if (!kIsWeb || FocusSessionController().snapshot.hasActiveSession) return;
    if (widget.snapshot.orbitRingsWeek.isEmpty) return;
    final todayRing = widget.snapshot.orbitRingsWeek.last;
    final avgRing =
        (todayRing.focusProgress + todayRing.habitsProgress + todayRing.tasksProgress) / 3.0;
    WebFocusBridge.updateFaviconOrbit(progress: avgRing, isFocusing: false);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = ProgressChartColors.focusAccent(context, isDark);
    final good = ProgressChartColors.habitsAccent(isDark);
    final accent = ProgressChartColors.tasksAccent(isDark);
    final muted = ProgressChartColors.muted(isDark);
    final s = widget.snapshot;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Top Hub KPI Strip (#7 Summary Banner)
        CalmCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ORBITAL PROGRESS HUB (ALL 7)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.0,
                            color: primary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Live telemetry across Momentum, Rings, Radar, Goals & Day-Flow',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11.5, color: muted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (widget.compactHeader)
                    OutlinedButton(
                      onPressed: () => setState(() => _expandAll = !_expandAll),
                      style: OutlinedButton.styleFrom(
                        minimumSize: Size.zero,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                      ),
                      child: Text(
                        _expandAll ? 'Deck View' : 'Expand All 7',
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _HubKpiPill(
                      label: 'Momentum',
                      value: '${s.currentMomentumScore}',
                      badge:
                          '${s.momentumDeltaPercent >= 0 ? '+' : ''}${s.momentumDeltaPercent}%',
                      color: primary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _HubKpiPill(
                      label: 'Rings Streak',
                      value: '${s.orbitRingsStreak}d',
                      badge: '${s.closedDaysThisWeek}/7 wk',
                      color: good,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _HubKpiPill(
                      label: 'Balance',
                      value: '${s.balanceScore}%',
                      badge: s.goalLeadLabel,
                      color: accent,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        if (!_expandAll) ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: List.generate(_trackerLabels.length, (i) {
                return Padding(
                  padding: EdgeInsets.only(
                    right: i < _trackerLabels.length - 1 ? 6 : 0,
                  ),
                  child: ProgressChipButton(
                    label: _trackerLabels[i],
                    selected: _activeIndex == i,
                    accentColor: primary,
                    onTap: () => setState(() => _activeIndex = i),
                  ),
                );
              }),
            ),
          ),
          const SizedBox(height: 12),
        ],

        if (_expandAll || _activeIndex == 0) ...[
          OrbitRingsCard(
            snapshot: s,
            onOpenHub: widget.onOpenFullInsights,
          ),
          const SizedBox(height: 12),
          MomentumCurveCard(snapshot: s),
          const SizedBox(height: 12),
          LifeBalanceRadarCard(snapshot: s),
          const SizedBox(height: 12),
          GoalPaceBurnupCard(snapshot: s, onOpenGoals: widget.onOpenGoals),
          const SizedBox(height: 12),
          PlannedVsCompletedCard(snapshot: s),
          const SizedBox(height: 12),
          DayFlowEnergyCard(snapshot: s),
          if (s.yearPixels365.isNotEmpty) ...[
            const SizedBox(height: 12),
            YearInPixelsCard(snapshot: s),
          ],
        ] else ...[
          _buildSelectedCard(s),
        ],
      ],
    );
  }

  Widget _buildSelectedCard(ProgressSnapshot s) {
    switch (_activeIndex) {
      case 1:
        return MomentumCurveCard(snapshot: s);
      case 2:
        return LifeBalanceRadarCard(snapshot: s);
      case 3:
        return GoalPaceBurnupCard(snapshot: s, onOpenGoals: widget.onOpenGoals);
      case 4:
        return PlannedVsCompletedCard(snapshot: s);
      case 5:
        return DayFlowEnergyCard(snapshot: s);
      case 6:
        return OrbitRingsCard(
          snapshot: s,
          onOpenHub: widget.onOpenFullInsights,
        );
      case 7:
      default:
        return YearInPixelsCard(snapshot: s);
    }
  }
}

class _HubKpiPill extends StatelessWidget {
  final String label;
  final String value;
  final String badge;
  final Color color;

  const _HubKpiPill({
    required this.label,
    required this.value,
    required this.badge,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.04)
            : Colors.black.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: color.withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10,
              color: ProgressChartColors.muted(isDark),
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          Wrap(
            spacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                value,
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
              Text(
                badge,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: ProgressChartColors.muted(isDark),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
