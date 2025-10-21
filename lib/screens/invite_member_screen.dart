import 'package:flutter/material.dart';
import '../repositories/workspace_repository.dart';

class InviteMemberScreen extends StatefulWidget {
  final String workspaceId;

  const InviteMemberScreen({super.key, required this.workspaceId});

  @override
  State<InviteMemberScreen> createState() => _InviteMemberScreenState();
}

class _InviteMemberScreenState extends State<InviteMemberScreen> {
  final _uidController = TextEditingController();
  final WorkspaceRepository _workspaceRepo = WorkspaceRepository();

  bool _loading = false;

  Future<void> _inviteByUid() async {
    final uid = _uidController.text.trim();
    if (uid.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Veuillez entrer un UID')),
      );
      return;
    }

    setState(() => _loading = true);
    try {
      await _workspaceRepo.inviteMember(widget.workspaceId, uid);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Invitation envoyée par UID ✅')),
      );
      _uidController.clear();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur invitation UID : $e')),
      );
    } finally {
      setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _uidController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Inviter un membre')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Inviter par UID :',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  TextField(
                    controller: _uidController,
                    decoration: const InputDecoration(
                      hintText: 'Entrez l’UID',
                    ),
                  ),
                  const SizedBox(height: 8),
                  ElevatedButton(
                    onPressed: _inviteByUid,
                    child: const Text('Envoyer invitation'),
                  ),
                ],
              ),
      ),
    );
  }
}
