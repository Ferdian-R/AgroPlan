import 'dart:async';
import 'package:flutter/material.dart';
import 'package:agroplan/domain/models/push_notification_message.dart';
import 'package:agroplan/ui/core/theme/app_colors.dart';
import 'package:agroplan/ui/core/theme/app_spacing.dart';
import 'package:agroplan/ui/core/theme/app_text_styles.dart';

/// Banner notifikasi in-app AgroPlan yang ditampilkan ketika pesan FCM
/// diterima saat aplikasi berada pada kondisi Foreground.
class InAppNotificationBanner {
  InAppNotificationBanner._();

  static OverlayEntry? _activeEntry;
  static Timer? _autoDismissTimer;

  static void show({
    required OverlayState overlay,
    required PushNotificationMessage notification,
    required VoidCallback onOpen,
    Duration duration = const Duration(seconds: 6),
  }) {
    dismiss();

    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (context) => _InAppNotificationOverlayWidget(
        notification: notification,
        onDismiss: dismiss,
        onOpen: () {
          dismiss();
          onOpen();
        },
      ),
    );

    _activeEntry = entry;
    overlay.insert(entry);
    _autoDismissTimer = Timer(duration, dismiss);
  }

  static void dismiss() {
    _autoDismissTimer?.cancel();
    _autoDismissTimer = null;
    if (_activeEntry != null) {
      try {
        _activeEntry!.remove();
      } catch (_) {}
      _activeEntry = null;
    }
  }
}

class _InAppNotificationOverlayWidget extends StatefulWidget {
  final PushNotificationMessage notification;
  final VoidCallback onDismiss;
  final VoidCallback onOpen;

  const _InAppNotificationOverlayWidget({
    required this.notification,
    required this.onDismiss,
    required this.onOpen,
  });

  @override
  State<_InAppNotificationOverlayWidget> createState() =>
      _InAppNotificationOverlayWidgetState();
}

class _InAppNotificationOverlayWidgetState
    extends State<_InAppNotificationOverlayWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, -1.2),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  IconData _iconForType(String type) {
    switch (type) {
      case PushNotificationType.planting:
        return Icons.spa_outlined;
      case PushNotificationType.conditionReport:
        return Icons.assignment_outlined;
      case PushNotificationType.maintenance:
        return Icons.agriculture_outlined;
      default:
        return Icons.notifications_active_outlined;
    }
  }

  Color _accentForType(String type) {
    switch (type) {
      case PushNotificationType.planting:
        return AppColors.primary;
      case PushNotificationType.conditionReport:
        return Colors.orange.shade800;
      case PushNotificationType.maintenance:
        return const Color(0xFF019484);
      default:
        return AppColors.primary;
    }
  }

  String _labelForType(String type) {
    switch (type) {
      case PushNotificationType.planting:
        return 'Rencana Tanam';
      case PushNotificationType.conditionReport:
        return 'Laporan Kondisi';
      case PushNotificationType.maintenance:
        return 'Jadwal Perawatan';
      default:
        return 'AgroPlan';
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = _accentForType(widget.notification.type);
    final topPadding = MediaQuery.of(context).padding.top + 10;

    return Positioned(
      top: topPadding,
      left: AppSpacing.screenPadding,
      right: AppSpacing.screenPadding,
      child: SlideTransition(
        position: _slideAnimation,
        child: Material(
          color: Colors.transparent,
          child: Dismissible(
            key: ValueKey(widget.notification.dedupSignature),
            direction: DismissDirection.up,
            onDismissed: (_) => widget.onDismiss(),
            child: Container(
              padding: const EdgeInsets.all(AppSpacing.p14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: AppSpacing.roundedCard,
                border: Border.all(
                  color: accent.withValues(alpha: 0.35),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.14),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      _iconForType(widget.notification.type),
                      color: accent,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                _labelForType(widget.notification.type),
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: accent,
                                ),
                              ),
                            ),
                            const Spacer(),
                            InkWell(
                              onTap: widget.onDismiss,
                              borderRadius: BorderRadius.circular(12),
                              child: const Padding(
                                padding: EdgeInsets.all(2),
                                child: Icon(
                                  Icons.close_rounded,
                                  size: 16,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Text(
                          widget.notification.title,
                          style: AppTextStyles.cardTitle.copyWith(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.notification.body,
                          style: AppTextStyles.cardSubtitle.copyWith(
                            fontSize: 12,
                            color: AppColors.textPrimary,
                            height: 1.35,
                          ),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextButton(
                              onPressed: widget.onDismiss,
                              style: TextButton.styleFrom(
                                foregroundColor: AppColors.textSecondary,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: const Text(
                                'Tutup',
                                style: TextStyle(fontSize: 12),
                              ),
                            ),
                            const SizedBox(width: 6),
                            FilledButton(
                              onPressed: widget.onOpen,
                              style: FilledButton.styleFrom(
                                backgroundColor: accent,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              child: const Text(
                                'Buka',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
