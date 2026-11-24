import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import '../../providers/blind_user_provider.dart';
import '../../models/scene_recording.dart';
import '../../utils/app_theme.dart';

class RecordingsSheet extends StatelessWidget {
  const RecordingsSheet({super.key});

  static void show(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const RecordingsSheet(),
    );
  }

  String _formatTimeAgo(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inSeconds < 60) return "Just now";
    if (diff.inMinutes < 60) return "${diff.inMinutes}m ago";
    if (diff.inHours < 24) return "${diff.inHours}h ago";
    return "${dt.day}/${dt.month} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}";
  }

  @override
  Widget build(BuildContext context) {
    final blindProvider = Provider.of<BlindUserProvider>(context);
    final themeController = Provider.of<ThemeController>(context);
    final palette = themeController.palette;
    final recordings = blindProvider.recordings;

    return DraggableScrollableSheet(
      initialChildSize: 0.75,
      minChildSize: 0.40,
      maxChildSize: 0.95,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: palette.bgDark,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.18),
                blurRadius: 20,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          child: Column(
            children: [
              // Grab Handle
              Center(
                child: Container(
                  margin: const EdgeInsets.only(top: 12, bottom: 8),
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: palette.isLight ? Colors.grey[300] : Colors.white24,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),

              // Sheet Header
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: palette.accent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: FaIcon(
                        FontAwesomeIcons.microphoneLines,
                        color: palette.accent,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "Audio Scene Recordings",
                            style: AppTheme.titleStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: palette.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            "${recordings.length} narration log${recordings.length == 1 ? '' : 's'} recorded",
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: palette.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (recordings.isNotEmpty)
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          foregroundColor: palette.alertRed,
                        ),
                        onPressed: () {
                          blindProvider.clearRecordings();
                        },
                        icon: const Icon(Icons.delete_sweep_rounded, size: 18),
                        label: const Text("Clear", style: TextStyle(fontWeight: FontWeight.w700)),
                      ),
                  ],
                ),
              ),

              const Divider(height: 1),

              // Recording List
              Expanded(
                child: recordings.isEmpty
                    ? _buildEmptyState(palette)
                    : ListView.separated(
                        controller: scrollController,
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                        itemCount: recordings.length,
                        separatorBuilder: (context, index) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final rec = recordings[index];
                          return _buildRecordingCard(context, blindProvider, palette, rec);
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildEmptyState(AppThemePalette palette) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: palette.accent.withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
              child: FaIcon(
                FontAwesomeIcons.solidCommentDots,
                size: 38,
                color: palette.accent.withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              "No Audio Recordings Yet",
              style: AppTheme.titleStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: palette.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              "When you tap 'Describe Ahead' on your goggles or camera, spoken scene guidance will be recorded here for later review.",
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: palette.textSecondary,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecordingCard(
    BuildContext context,
    BlindUserProvider provider,
    AppThemePalette palette,
    SceneRecording rec,
  ) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.bgCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: rec.isHazard
              ? palette.alertRed.withValues(alpha: 0.35)
              : palette.border,
          width: rec.isHazard ? 1.5 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Tag and timestamp row
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: rec.isHazard
                      ? palette.alertRed.withValues(alpha: 0.12)
                      : palette.accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      rec.isHazard ? Icons.warning_rounded : Icons.explore_rounded,
                      size: 13,
                      color: rec.isHazard ? palette.alertRed : palette.accent,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      rec.promptType.toUpperCase(),
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: rec.isHazard ? palette.alertRed : palette.accent,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              Text(
                _formatTimeAgo(rec.timestamp),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: palette.textSecondary,
                ),
              ),
              const SizedBox(width: 6),
              GestureDetector(
                onTap: () => provider.deleteRecording(rec.id),
                child: Icon(
                  Icons.close_rounded,
                  size: 16,
                  color: palette.textSecondary.withValues(alpha: 0.6),
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          // Spoken Text Quote
          Text(
            rec.spokenText,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: palette.textPrimary,
              height: 1.4,
            ),
          ),

          const SizedBox(height: 12),

          // Action row: Play Audio button + model telemetry badge
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: rec.isHazard ? palette.alertRed : palette.accent,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  elevation: 0,
                ),
                onPressed: () => provider.playRecording(rec),
                icon: const Icon(Icons.volume_up_rounded, size: 16, color: Colors.white),
                label: const Text(
                  "Replay Audio",
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
                ),
              ),
              Text(
                "${rec.inferenceTimeSec.toStringAsFixed(2)}s • ${rec.modelId}",
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: palette.textSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
