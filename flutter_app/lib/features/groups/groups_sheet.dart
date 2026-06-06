import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/network/groups_api.dart';
import '../feed/faithlink_palette.dart';
import 'groups_controller.dart';

Future<void> showGroupsSheet(BuildContext context, WidgetRef ref) async {
  await ref.read(groupsControllerProvider.notifier).refresh();
  if (!context.mounted) return;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => const _GroupsSheet(),
  );
}

class _GroupsSheet extends ConsumerStatefulWidget {
  const _GroupsSheet();

  @override
  ConsumerState<_GroupsSheet> createState() => _GroupsSheetState();
}

class _GroupsSheetState extends ConsumerState<_GroupsSheet> {
  int _tab = 0;
  final _nameController = TextEditingController();
  final _descController = TextEditingController();
  final _inviteCodeController = TextEditingController();
  bool _creating = false;
  bool _joiningByCode = false;
  String _visibility = 'public';

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    _inviteCodeController.dispose();
    super.dispose();
  }

  Future<void> _joinByInviteCode() async {
    final code = _inviteCodeController.text.trim();
    if (code.isEmpty || _joiningByCode) return;
    setState(() => _joiningByCode = true);
    final g = await ref.read(groupsControllerProvider.notifier).joinGroupByCode(code);
    if (!mounted) return;
    setState(() => _joiningByCode = false);
    if (g != null) {
      _inviteCodeController.clear();
      if (context.mounted) {
        Navigator.pop(context);
        context.push('/group/${g.id}');
      }
    } else if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Invalid invite code. Check with the group owner.')),
      );
    }
  }

  Future<void> _createGroup() async {
    final name = _nameController.text.trim();
    if (name.isEmpty || _creating) return;
    setState(() => _creating = true);
    final g = await ref.read(groupsControllerProvider.notifier).createGroup(
      name,
      description: _descController.text.trim().isEmpty ? null : _descController.text.trim(),
      visibility: _visibility,
    );
    if (!mounted) return;
    setState(() => _creating = false);
    if (g != null) {
      _nameController.clear();
      _descController.clear();
      setState(() => _tab = 0);
      if (context.mounted) context.push('/group/${g.id}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(groupsControllerProvider);
    final notifier = ref.read(groupsControllerProvider.notifier);

    return DraggableScrollableSheet(
      initialChildSize: 0.78,
      minChildSize: 0.45,
      maxChildSize: 0.92,
      builder: (context, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: FaithlinkPalette.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
                child: Row(
                  children: [
                    const Text(
                      'Fellowship Groups',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                    ),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    ChoiceChip(
                      label: Text('My groups (${state.mine.length})'),
                      selected: _tab == 0,
                      onSelected: (_) => setState(() => _tab = 0),
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: Text('Discover (${state.discover.length})'),
                      selected: _tab == 1,
                      onSelected: (_) => setState(() => _tab = 1),
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: const Text('Create'),
                      selected: _tab == 2,
                      onSelected: (_) => setState(() => _tab = 2),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _inviteCodeController,
                        textCapitalization: TextCapitalization.characters,
                        decoration: const InputDecoration(
                          hintText: 'Private group invite code',
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: _joiningByCode ? null : _joinByInviteCode,
                      style: FilledButton.styleFrom(backgroundColor: FaithlinkPalette.greenLight),
                      child: _joiningByCode
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : const Text('Join'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: state.isLoading && state.mine.isEmpty && state.discover.isEmpty
                    ? const Center(child: CircularProgressIndicator(color: FaithlinkPalette.greenLight))
                    : ListView(
                        controller: scrollController,
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                        children: [
                          if (_tab == 0) ...[
                            if (state.mine.isEmpty)
                              const Text(
                                'You have not joined any groups yet.\nBrowse Discover or create one.',
                                style: TextStyle(color: FaithlinkPalette.text3),
                              )
                            else
                              ...state.mine.map((g) => _GroupTile(
                                    group: g,
                                    onOpen: () {
                                      Navigator.pop(context);
                                      context.push('/group/${g.id}');
                                    },
                                    onLeave: g.isMember ? () => notifier.leaveGroup(g.id) : null,
                                  )),
                          ],
                          if (_tab == 1) ...[
                            if (state.discover.isEmpty)
                              const Text('No public groups to discover right now.', style: TextStyle(color: FaithlinkPalette.text3))
                            else
                              ...state.discover.map((g) => _GroupTile(
                                    group: g,
                                    onOpen: () {
                                      Navigator.pop(context);
                                      context.push('/group/${g.id}');
                                    },
                                    onJoin: () => notifier.joinGroup(g.id),
                                  )),
                          ],
                          if (_tab == 2) ...[
                            TextField(
                              controller: _nameController,
                              decoration: const InputDecoration(
                                labelText: 'Group name',
                                hintText: 'e.g. Nashville Prayer Circle',
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _descController,
                              maxLines: 3,
                              decoration: const InputDecoration(
                                labelText: 'Description (optional)',
                              ),
                            ),
                            const SizedBox(height: 12),
                            SegmentedButton<String>(
                              segments: const [
                                ButtonSegment(value: 'public', label: Text('Public'), icon: Icon(Icons.public)),
                                ButtonSegment(value: 'private', label: Text('Private'), icon: Icon(Icons.lock)),
                              ],
                              selected: {_visibility},
                              onSelectionChanged: (s) {
                                if (s.isNotEmpty) setState(() => _visibility = s.first);
                              },
                            ),
                            const SizedBox(height: 16),
                            FilledButton(
                              onPressed: _creating ? null : _createGroup,
                              style: FilledButton.styleFrom(backgroundColor: FaithlinkPalette.greenLight),
                              child: _creating
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                    )
                                  : const Text('Create group'),
                            ),
                          ],
                        ],
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _GroupTile extends StatelessWidget {
  const _GroupTile({
    required this.group,
    required this.onOpen,
    this.onJoin,
    this.onLeave,
  });

  final FellowshipGroup group;
  final VoidCallback onOpen;
  final Future<bool> Function()? onJoin;
  final Future<bool> Function()? onLeave;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: const CircleAvatar(child: Icon(Icons.groups_2)),
        title: Row(
          children: [
            if (group.visibility == 'private') ...[
              const Icon(Icons.lock, size: 16, color: FaithlinkPalette.text3),
              const SizedBox(width: 6),
            ],
            Expanded(child: Text(group.name, style: const TextStyle(fontWeight: FontWeight.w600))),
          ],
        ),
        subtitle: Text(
          '${group.memberCount} members${group.visibility == 'private' ? ' · Private' : ''}${group.description != null ? ' · ${group.description}' : ''}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        onTap: onOpen,
        trailing: onJoin != null
            ? FilledButton(
                onPressed: () => onJoin!(),
                style: FilledButton.styleFrom(
                  backgroundColor: FaithlinkPalette.greenLight,
                  visualDensity: VisualDensity.compact,
                ),
                child: const Text('Join'),
              )
            : onLeave != null
                ? TextButton(onPressed: () => onLeave!(), child: const Text('Leave'))
                : null,
      ),
    );
  }
}
