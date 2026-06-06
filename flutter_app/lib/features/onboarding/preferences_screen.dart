import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:go_router/go_router.dart";
import 'package:image_picker/image_picker.dart';
import 'dart:io';

import "../../core/state/app_session.dart";
import "../../core/network/feed_api.dart";
import "preferences_controller.dart";

class PreferencesScreen extends ConsumerStatefulWidget {
  const PreferencesScreen({super.key, this.isOnboarding = false});

  final bool isOnboarding;

  @override
  ConsumerState<PreferencesScreen> createState() => _PreferencesScreenState();
}

class _PreferencesScreenState extends ConsumerState<PreferencesScreen> {
  late final TextEditingController _usernameCtrl;
  late final TextEditingController _bioCtrl;

  @override
  void initState() {
    super.initState();
    final u = ref.read(appSessionProvider).user;
    final suggested = u?.username ?? _computeSuggested(u);
    _usernameCtrl = TextEditingController(text: suggested ?? "");
    _bioCtrl = TextEditingController(text: u?.bio ?? "");
    // seed controller values into notifier state for save
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(preferencesControllerProvider.notifier).setUsername(_usernameCtrl.text.trim().isEmpty ? null : _usernameCtrl.text.trim());
        ref.read(preferencesControllerProvider.notifier).setBio(_bioCtrl.text.trim().isEmpty ? null : _bioCtrl.text.trim());
      }
    });
  }

  String? _computeSuggested(SessionUser? u) {
    if (u?.username != null && u!.username!.trim().isNotEmpty) return u.username!.trim();
    final phone = u?.phone;
    if (phone != null && phone.isNotEmpty) {
      final d = phone.replaceAll(RegExp(r'\D'), '');
      if (d.length >= 4) return 'user${d.substring(d.length - 4)}';
      if (d.isNotEmpty) return 'user$d';
    }
    if (u != null && u.email.isNotEmpty) return u.email.split('@').first;
    return null;
  }

  @override
  void dispose() {
    _usernameCtrl.dispose();
    _bioCtrl.dispose();
    super.dispose();
  }

  // Human-friendly labels
  static const _languages = <String, String>{
    "en": "English",
    "fr": "Français",
    "es": "Español",
    "pt": "Português",
  };

  static const _denominations = <String, String>{
    "non_denom": "Non-denominational",
    "pentecostal": "Pentecostal",
    "evangelical": "Evangelical",
    "baptist": "Baptist",
    "catholic": "Catholic",
    "orthodox": "Orthodox",
    "other": "Other",
  };

  static const _interests = <String, String>{
    "prayer": "Prayer",
    "discipleship": "Discipleship",
    "worship": "Worship",
    "bible_study": "Bible Study",
    "youth": "Youth Ministry",
    "family": "Family",
    "outreach": "Outreach",
  };

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(preferencesControllerProvider);
    final notifier = ref.read(preferencesControllerProvider.notifier);

    final canSave = state.language.isNotEmpty &&
        state.denomination.isNotEmpty &&
        (!widget.isOnboarding || state.gender != null);

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 12),

              // Refined small logo header (elegant, consistent with new social UI)
              Center(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Image.asset(
                    'assets/images/koino_logo.jpg',
                    width: 52,
                    height: 52,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Center(
                child: Text(
                  "KoinoApp",
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                  ),
                ),
              ),

              const SizedBox(height: 28),

              // ignore: prefer_const_constructors
              Text(
                widget.isOnboarding ? "A few quick questions" : "Preferences",
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 6),
              // ignore: prefer_const_constructors
              Text(
                widget.isOnboarding
                    ? "Help us personalize your experience in the community."
                    : "Update your language, denomination, and interests.",
                style: TextStyle(fontSize: 15, color: Colors.grey[600], height: 1.35),
              ),

              const SizedBox(height: 20),

              // Profile basics at registration / edit: username (default, not phone), bio, avatar (our generated + gallery)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text("Your profile", style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 4),
                      Text(
                        widget.isOnboarding
                            ? "Choose a username (this will be your display name, not your phone), add a short bio and photo."
                            : "Update your username, bio and profile photo.",
                        style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                      ),
                      const SizedBox(height: 16),

                      // Username (primary display, not phone number)
                      TextField(
                        controller: _usernameCtrl,
                        decoration: const InputDecoration(
                          labelText: "Username",
                          hintText: "e.g. gracewalker",
                          prefixText: "@",
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        onChanged: (v) => notifier.setUsername(v.trim().isEmpty ? null : v.trim()),
                      ),
                      const SizedBox(height: 12),

                      Text("I am a", style: Theme.of(context).textTheme.titleSmall),
                      const SizedBox(height: 8),
                      SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(value: 'male', label: Text('Brother'), icon: Icon(Icons.male)),
                          ButtonSegment(value: 'female', label: Text('Sister'), icon: Icon(Icons.female)),
                        ],
                        selected: state.gender != null ? {state.gender!} : <String>{},
                        emptySelectionAllowed: true,
                        onSelectionChanged: (s) => notifier.setGender(s.isEmpty ? null : s.first),
                      ),
                      const SizedBox(height: 12),

                      // Bio
                      TextField(
                        controller: _bioCtrl,
                        decoration: const InputDecoration(
                          labelText: "Bio",
                          hintText: "Share a short intro (e.g. prayer warrior & coffee lover)",
                          border: OutlineInputBorder(),
                        ),
                        maxLines: 2,
                        maxLength: 120,
                        onChanged: (v) => notifier.setBio(v.trim().isEmpty ? null : v.trim()),
                      ),
                      const SizedBox(height: 16),

                      // Avatar choices: the 2 generated profile pics + gallery + none
                      const Text("Profile photo", style: TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 12,
                        runSpacing: 8,
                        children: [
                          // None / initials
                          _AvatarChoice(
                            imagePath: null,
                            isSelected: state.avatarUrl == null,
                            initial: (ref.read(appSessionProvider).user?.displayName ?? "M")[0].toUpperCase(),
                            onTap: () => notifier.setAvatarUrl(null),
                            primary: Theme.of(context).colorScheme.primary,
                          ),
                          // Generated avatar 1 (woman)
                          _AvatarChoice(
                            imagePath: 'assets/images/avatars/avatar_woman.jpg',
                            isSelected: state.avatarUrl == 'assets/images/avatars/avatar_woman.jpg',
                            onTap: () => notifier.setAvatarUrl('assets/images/avatars/avatar_woman.jpg'),
                            primary: Theme.of(context).colorScheme.primary,
                          ),
                          // Generated avatar 2 (man)
                          _AvatarChoice(
                            imagePath: 'assets/images/avatars/avatar_man.jpg',
                            isSelected: state.avatarUrl == 'assets/images/avatars/avatar_man.jpg',
                            onTap: () => notifier.setAvatarUrl('assets/images/avatars/avatar_man.jpg'),
                            primary: Theme.of(context).colorScheme.primary,
                          ),
                          // If a custom gallery file is currently selected, show it as a previewable choice
                          if (state.avatarUrl != null &&
                              !state.avatarUrl!.startsWith('http') &&
                              !state.avatarUrl!.startsWith('assets/'))
                            _AvatarChoice(
                              imagePath: state.avatarUrl,
                              isSelected: true,
                              onTap: () async {
                                // Allow re-picking directly from the preview
                                final picker = ImagePicker();
                                final picked = await picker.pickImage(source: ImageSource.gallery);
                                if (picked != null) {
                                  try {
                                    final api = ref.read(feedApiProvider);
                                    final serverUrl = await api.uploadMedia(picked.path);
                                    notifier.setAvatarUrl(serverUrl);
                                  } catch (e) {
                                    notifier.setAvatarUrl(picked.path); // fallback local for this device
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(content: Text('Avatar upload failed (local fallback): $e')),
                                      );
                                    }
                                  }
                                }
                              },
                              primary: Theme.of(context).colorScheme.primary,
                            ),
                          // Pick from gallery (real local path, like feed uploads)
                          InkWell(
                            onTap: () async {
                              final picker = ImagePicker();
                              final picked = await picker.pickImage(source: ImageSource.gallery);
                              if (picked != null) {
                                try {
                                  final api = ref.read(feedApiProvider);
                                  final serverUrl = await api.uploadMedia(picked.path);
                                  notifier.setAvatarUrl(serverUrl);
                                } catch (e) {
                                  notifier.setAvatarUrl(picked.path);
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text('Avatar upload failed (local fallback): $e')),
                                    );
                                  }
                                }
                              }
                            },
                            child: Column(
                              children: [
                                Container(
                                  width: 56,
                                  height: 56,
                                  decoration: BoxDecoration(
                                    color: Colors.grey.shade100,
                                    shape: BoxShape.circle,
                                    border: Border.all(color: Colors.grey.shade300),
                                  ),
                                  child: const Icon(Icons.photo_camera_outlined, color: Colors.grey),
                                ),
                                const SizedBox(height: 4),
                                const Text("Gallery", style: TextStyle(fontSize: 10, color: Colors.grey)),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (state.avatarUrl != null && !state.avatarUrl!.startsWith('assets/'))
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            state.avatarUrl!.startsWith('http') ? "Uploaded profile photo" : "Using photo from your gallery (local)",
                            style: TextStyle(fontSize: 11, color: Colors.green[700]),
                          ),
                        ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 12),

              // Language - elegant chip row
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text("Preferred language", style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _languages.entries.map((entry) {
                          final selected = state.language == entry.key;
                          return ChoiceChip(
                            label: Text(entry.value),
                            selected: selected,
                            onSelected: (_) => notifier.setLanguage(entry.key),
                            selectedColor: Theme.of(context).colorScheme.primary,
                            labelStyle: TextStyle(
                              color: selected ? Colors.white : Colors.black87,
                              fontWeight: FontWeight.w500,
                            ),
                            backgroundColor: const Color(0xFFF7F7F7),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 12),

              // Denomination - sophisticated tiles in card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text("Church / Denomination", style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _denominations.entries.map((entry) {
                          final selected = state.denomination == entry.key;
                          return InkWell(
                            onTap: () => notifier.setDenomination(entry.key),
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                              decoration: BoxDecoration(
                                color: selected ? const Color(0xFFE8F5E9) : const Color(0xFFF7F7F7),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: selected ? Theme.of(context).colorScheme.primary : Colors.transparent,
                                  width: 1.5,
                                ),
                              ),
                              child: Text(
                                entry.value,
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: selected ? Theme.of(context).colorScheme.primary : Colors.black87,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 12),

              // Interests - modern filter area
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text("What interests you?", style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 4),
                      Text(
                        "Select all that apply",
                        style: TextStyle(fontSize: 13, color: Colors.grey[600]),
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _interests.entries.map((entry) {
                          final selected = state.interests.contains(entry.key);
                          return FilterChip(
                            label: Text(entry.value),
                            selected: selected,
                            onSelected: (_) => notifier.toggleInterest(entry.key),
                            selectedColor: Theme.of(context).colorScheme.primary,
                            checkmarkColor: Colors.white,
                            labelStyle: TextStyle(
                              color: selected ? Colors.white : Colors.black87,
                              fontWeight: FontWeight.w500,
                            ),
                            backgroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                              side: BorderSide(
                                color: selected ? Theme.of(context).colorScheme.primary : Colors.grey.shade300,
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 32),

              // Save button
              SizedBox(
                height: 56,
                width: double.infinity,
                child: FilledButton(
                  onPressed: (state.isSaving || !canSave)
                      ? null
                      : () async {
                          await notifier.save();
                          final err = ref.read(preferencesControllerProvider).errorMessage;
                          if (err == null && mounted) {
                            // Router redirect will fire automatically
                            // ignore: use_build_context_synchronously
                            context.go("/home");
                          }
                        },
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF006D5B),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                    elevation: 0,
                  ),
                  child: state.isSaving
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.6, color: Colors.white),
                        )
                      : Text(
                          widget.isOnboarding ? "Save & Continue" : "Save",
                          style: const TextStyle(
                            fontSize: 16.2,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.4,
                          ),
                        ),
                ),
              ),

              if (state.errorMessage != null) ...[
                const SizedBox(height: 16),
                Text(
                  state.errorMessage!,
                  style: TextStyle(color: Colors.red[700], fontSize: 14, height: 1.35),
                  textAlign: TextAlign.center,
                ),
              ],

              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

class _AvatarChoice extends StatelessWidget {
  const _AvatarChoice({
    required this.imagePath,
    required this.isSelected,
    required this.onTap,
    required this.primary,
    this.initial,
  });

  final String? imagePath;
  final bool isSelected;
  final VoidCallback onTap;
  final Color primary;
  final String? initial;

  @override
  Widget build(BuildContext context) {
    final isAsset = imagePath != null && imagePath!.startsWith('assets/');
    final isFile = imagePath != null && !imagePath!.startsWith('http') && !isAsset;
    return InkWell(
      onTap: onTap,
      child: Stack(
        children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: primary.withValues(alpha: 0.1),
            backgroundImage: imagePath == null
                ? null
                : (isAsset
                    ? AssetImage(imagePath!) as ImageProvider<Object>
                    : (isFile
                        ? FileImage(File(imagePath!)) as ImageProvider<Object>
                        : NetworkImage(imagePath!) as ImageProvider<Object>)),
            child: imagePath == null && initial != null
                ? Text(
                    initial!,
                    style: TextStyle(color: primary, fontWeight: FontWeight.w700, fontSize: 20),
                  )
                : null,
          ),
          if (isSelected)
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                decoration: BoxDecoration(color: primary, shape: BoxShape.circle),
                padding: const EdgeInsets.all(2),
                child: const Icon(Icons.check, size: 14, color: Colors.white),
              ),
            ),
        ],
      ),
    );
  }
}
