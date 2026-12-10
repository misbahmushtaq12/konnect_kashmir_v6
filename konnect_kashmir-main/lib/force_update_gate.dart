import 'dart:io';

import 'package:flutter/material.dart';
import 'package:in_app_update/in_app_update.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'l10n/l10n.dart';
import 'theme/app_theme.dart';

/// Blocks the Android app until the user installs the newer version that is on
/// Google Play. If the check fails (offline, or a build not installed from
/// Play), the app opens normally.
class ForceUpdateGate extends StatefulWidget {
  const ForceUpdateGate({super.key, required this.child});
  final Widget child;

  @override
  State<ForceUpdateGate> createState() => _ForceUpdateGateState();
}

class _ForceUpdateGateState extends State<ForceUpdateGate>
    with WidgetsBindingObserver {
  bool _blocked = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _check();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_blocked) _check();
  }

  /// False when Play could not show its update screen.
  Future<bool> _check() async {
    if (!Platform.isAndroid || _busy) return true;
    _busy = true;
    try {
      final info = await InAppUpdate.checkForUpdate();
      final needed =
          info.updateAvailability == UpdateAvailability.updateAvailable ||
              info.updateAvailability ==
                  UpdateAvailability.developerTriggeredUpdateInProgress;
      if (mounted) setState(() => _blocked = needed);
      if (!needed) return true;
      if (!info.immediateUpdateAllowed) return false;
      return await InAppUpdate.performImmediateUpdate() !=
          AppUpdateResult.inAppUpdateFailed;
    } catch (e) {
      debugPrint('Update check failed: $e');
      return false;
    } finally {
      _busy = false;
    }
  }

  /// The Update button. When Play cannot run the update inside the app, the
  /// app's Play Store page opens instead, so a tap always leads to the update.
  Future<void> _update() async {
    if (await _check()) return;
    try {
      final app = await PackageInfo.fromPlatform();
      await launchUrl(
        Uri.https('play.google.com', '/store/apps/details',
            {'id': app.packageName}),
        mode: LaunchMode.externalApplication,
      );
    } catch (e) {
      debugPrint('Could not open the Play Store: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_blocked) return widget.child;
    final l = context.l10n;
    // The app keeps its layout left-to-right in every language, so Urdu text
    // is given its right-to-left direction here.
    final direction =
        l.localeName == 'ur' ? TextDirection.rtl : TextDirection.ltr;
    return Scaffold(
      // The app's Scaffolds are transparent and no page background is behind
      // this screen, so it paints its own (as BlockedAccountScreen does).
      backgroundColor: AppColors.baseBg(Theme.of(context)),
      body: Center(
        // The app's ElevatedButtons are full width, so the screen keeps them
        // off its edges.
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l.forceUpdateMessage,
                  textAlign: TextAlign.center, textDirection: direction),
              const SizedBox(height: 16),
              ElevatedButton(
                  onPressed: _update,
                  child:
                      Text(l.forceUpdateButton, textDirection: direction)),
            ],
          ),
        ),
      ),
    );
  }
}
