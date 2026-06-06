import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:go_router/go_router.dart";

import "../../core/state/app_session.dart";
import "account_controller.dart";

class AccountSecurityScreen extends ConsumerStatefulWidget {
  const AccountSecurityScreen({super.key});

  @override
  ConsumerState<AccountSecurityScreen> createState() => _AccountSecurityScreenState();
}

class _AccountSecurityScreenState extends ConsumerState<AccountSecurityScreen> {
  final _totpCtrl = TextEditingController();
  final _disableTotpCtrl = TextEditingController();
  final _blockUserIdCtrl = TextEditingController();
  final _blockReasonCtrl = TextEditingController();

  @override
  void dispose() {
    _totpCtrl.dispose();
    _disableTotpCtrl.dispose();
    _blockUserIdCtrl.dispose();
    _blockReasonCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(accountSecurityControllerProvider);
    final controller = ref.read(accountSecurityControllerProvider.notifier);
    final primary = Theme.of(context).colorScheme.primary;

    return Scaffold(
      appBar: AppBar(
        title: const Text("Account & Security"),
        backgroundColor: primary,
        foregroundColor: Colors.white,
      ),
      body: state.isLoading && state.twoFaStatus == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (state.errorMessage != null)
                  _Banner(message: state.errorMessage!, isError: true),
                if (state.successMessage != null)
                  _Banner(message: state.successMessage!, isError: false),
                _SectionTitle("Two-factor authentication"),
                _TwoFaCard(state: state, controller: controller, totpCtrl: _totpCtrl, disableTotpCtrl: _disableTotpCtrl),
                const SizedBox(height: 20),
                _SectionTitle("Notifications"),
                _ActionTile(
                  icon: Icons.notifications_active_outlined,
                  title: "Push notification preferences",
                  subtitle: "Choose which alerts you receive on this device",
                  onTap: () => context.push("/notification-preferences"),
                ),
                const SizedBox(height: 20),
                _SectionTitle("Your data"),
                _ActionTile(
                  icon: Icons.download_outlined,
                  title: "Export account data",
                  subtitle: "Download a JSON copy of your profile and activity",
                  onTap: state.isLoading ? null : controller.exportAccountData,
                ),
                const SizedBox(height: 20),
                _SectionTitle("Security activity"),
                if (state.securityEvents.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Text("No recent security events.", style: TextStyle(color: Colors.grey)),
                  )
                else
                  ...state.securityEvents.take(10).map(
                        (e) => ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(Icons.shield_outlined, color: primary),
                          title: Text(_formatEventType(e.eventType)),
                          subtitle: Text(_formatWhen(e.createdAt)),
                        ),
                      ),
                const SizedBox(height: 20),
                _SectionTitle("Blocked users"),
                TextField(
                  controller: _blockUserIdCtrl,
                  decoration: const InputDecoration(
                    labelText: "User ID to block",
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _blockReasonCtrl,
                  decoration: const InputDecoration(
                    labelText: "Reason (optional)",
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(
                    onPressed: state.isLoading
                        ? null
                        : () {
                            final id = _blockUserIdCtrl.text.trim();
                            if (id.isEmpty) return;
                            controller.blockUser(id, reason: _blockReasonCtrl.text.trim());
                            _blockUserIdCtrl.clear();
                            _blockReasonCtrl.clear();
                          },
                    child: const Text("Block user"),
                  ),
                ),
                if (state.blockedUsers.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text("No blocked users.", style: TextStyle(color: Colors.grey)),
                  )
                else
                  ...state.blockedUsers.map(
                    (b) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(b.username ?? b.blockedUserId),
                      subtitle: Text(b.reason ?? "Blocked ${_formatWhen(b.createdAt)}"),
                      trailing: IconButton(
                        icon: const Icon(Icons.remove_circle_outline, color: Colors.redAccent),
                        onPressed: () => controller.unblockUser(b.blockedUserId),
                      ),
                    ),
                  ),
                const SizedBox(height: 20),
                _SectionTitle("More"),
                _ActionTile(
                  icon: Icons.church_outlined,
                  title: "Church directory",
                  subtitle: "Find and connect with local churches",
                  onTap: () => context.push("/church-directory"),
                ),
                _ActionTile(
                  icon: Icons.family_restroom_outlined,
                  title: "Parental controls",
                  subtitle: "Coming soon for ages 13–17",
                  onTap: () => context.push("/parental-controls"),
                ),
                const SizedBox(height: 24),
                _SectionTitle("Danger zone"),
                OutlinedButton.icon(
                  onPressed: state.isLoading ? null : () => _confirmDelete(context, controller),
                  icon: const Icon(Icons.delete_forever, color: Colors.redAccent),
                  label: const Text("Delete account", style: TextStyle(color: Colors.redAccent)),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Colors.redAccent),
                    minimumSize: const Size.fromHeight(48),
                  ),
                ),
                const SizedBox(height: 32),
              ],
            ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, AccountSecurityController controller) async {
    final confirmCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Delete account?"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text("This permanently deactivates your account. Type DELETE to confirm."),
            const SizedBox(height: 12),
            TextField(
              controller: confirmCtrl,
              decoration: const InputDecoration(border: OutlineInputBorder(), hintText: "DELETE"),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("Cancel")),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, confirmCtrl.text.trim() == "DELETE"),
            child: const Text("Delete"),
          ),
        ],
      ),
    );
    confirmCtrl.dispose();
    if (ok != true || !context.mounted) return;

    final deleted = await controller.deleteAccount();
    if (deleted && context.mounted) {
      await ref.read(appSessionProvider.notifier).logout();
      if (context.mounted) context.go("/login");
    }
  }

  String _formatEventType(String type) {
    return type.replaceAll("_", " ").split(" ").map((w) {
      if (w.isEmpty) return w;
      return "${w[0].toUpperCase()}${w.substring(1)}";
    }).join(" ");
  }

  String _formatWhen(DateTime dt) {
    return "${dt.year}-${dt.month.toString().padLeft(2, "0")}-${dt.day.toString().padLeft(2, "0")} "
        "${dt.hour.toString().padLeft(2, "0")}:${dt.minute.toString().padLeft(2, "0")}";
  }
}

class _TwoFaCard extends StatelessWidget {
  const _TwoFaCard({
    required this.state,
    required this.controller,
    required this.totpCtrl,
    required this.disableTotpCtrl,
  });

  final AccountSecurityState state;
  final AccountSecurityController controller;
  final TextEditingController totpCtrl;
  final TextEditingController disableTotpCtrl;

  @override
  Widget build(BuildContext context) {
    final enabled = state.twoFaStatus?.enabled == true;
    final pending = state.setupSecret != null;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(enabled ? Icons.verified_user : Icons.security, color: Theme.of(context).colorScheme.primary),
                const SizedBox(width: 8),
                Text(
                  enabled ? "2FA enabled" : "2FA disabled",
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              enabled
                  ? "You'll need an authenticator code when signing in on new devices."
                  : "Add an extra layer of security with an authenticator app.",
              style: TextStyle(color: Colors.grey[700], height: 1.3),
            ),
            const SizedBox(height: 12),
            if (!enabled && !pending)
              FilledButton(onPressed: state.isLoading ? null : controller.startTwoFaSetup, child: const Text("Enable 2FA")),
            if (pending) ...[
              const Text("Setup secret (tap to copy):", style: TextStyle(fontWeight: FontWeight.w500)),
              const SizedBox(height: 4),
              SelectableText(
                state.setupSecret ?? "",
                style: const TextStyle(fontFamily: "monospace"),
              ),
              IconButton(
                icon: const Icon(Icons.copy),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: state.setupSecret ?? ""));
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Secret copied")));
                },
              ),
              TextField(
                controller: totpCtrl,
                keyboardType: TextInputType.number,
                maxLength: 6,
                decoration: const InputDecoration(
                  labelText: "Authenticator code",
                  border: OutlineInputBorder(),
                  counterText: "",
                ),
              ),
              FilledButton(
                onPressed: state.isLoading ? null : () => controller.confirmTwoFa(totpCtrl.text.trim()),
                child: const Text("Confirm & enable"),
              ),
            ],
            if (enabled) ...[
              TextField(
                controller: disableTotpCtrl,
                keyboardType: TextInputType.number,
                maxLength: 6,
                decoration: const InputDecoration(
                  labelText: "Code to disable 2FA",
                  border: OutlineInputBorder(),
                  counterText: "",
                ),
              ),
              OutlinedButton(
                onPressed: state.isLoading ? null : () => controller.disableTwoFa(disableTotpCtrl.text.trim()),
                child: const Text("Disable 2FA"),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.message, required this.isError});
  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isError ? Colors.red.shade50 : Colors.green.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: isError ? Colors.red.shade200 : Colors.green.shade200),
      ),
      child: Text(message, style: TextStyle(color: isError ? Colors.red.shade900 : Colors.green.shade900)),
    );
  }
}
