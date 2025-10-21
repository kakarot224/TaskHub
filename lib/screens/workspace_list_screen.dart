// lib/screens/workspace_list_screen.dart
import 'package:flutter/material.dart';
import '../models/workspace_model.dart';
import '../repositories/workspace_repository.dart' as repo;
import 'invite_member_screen.dart';
import 'create_workspace_screen.dart';
import 'workspace_tasks_screen.dart';

class WorkspaceListScreen extends StatefulWidget {
  final List<Workspace> workspaces;
  final String localUserUid;
  final VoidCallback? onWorkspaceDeleted;

  const WorkspaceListScreen({
    super.key,
    required this.workspaces,
    required this.localUserUid,
    this.onWorkspaceDeleted,
  });

  @override
  State<WorkspaceListScreen> createState() => _WorkspaceListScreenState();
}

class _WorkspaceListScreenState extends State<WorkspaceListScreen> with SingleTickerProviderStateMixin {
  late List<Workspace> _workspaces;
  bool _loading = true;
  final repo.WorkspaceRepository _workspaceRepo = repo.WorkspaceRepository();
  late AnimationController _animationController;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _workspaces = widget.workspaces;
    _loadWorkspaces();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _loadWorkspaces() async {
    setState(() => _loading = true);
    try {
      final workspaces = await _workspaceRepo.getUserWorkspaces(widget.localUserUid);
      if (mounted) {
        setState(() {
          _workspaces = workspaces;
          _loading = false;
        });
        _animationController.forward();
      }
    } catch (e) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _deleteWorkspace(Workspace workspace) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Icon(Icons.warning_rounded, color: Color(0xFFEF4444)),
            SizedBox(width: 12),
            Text('Supprimer ?'),
          ],
        ),
        content: Text(
          'Voulez-vous vraiment supprimer "${workspace.name}" ? Cette action est irréversible.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('Annuler', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Color(0xFFEF4444),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: Text('Supprimer'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await _workspaceRepo.deleteWorkspace(workspace.id);
      setState(() {
        _workspaces.removeWhere((w) => w.id == workspace.id);
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                Icon(Icons.check_circle, color: Colors.white),
                SizedBox(width: 12),
                Text('Workspace supprimé'),
              ],
            ),
            backgroundColor: Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
      }
      if (widget.onWorkspaceDeleted != null) widget.onWorkspaceDeleted!();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur: $e'),
            backgroundColor: Color(0xFFEF4444),
          ),
        );
      }
    }
  }

  Future<void> _editWorkspace(Workspace workspace) async {
    final nameController = TextEditingController(text: workspace.name);
    final descController = TextEditingController(text: workspace.description ?? '');

    final result = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Modifier Workspace', style: TextStyle(fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              decoration: InputDecoration(
                labelText: 'Nom',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                prefixIcon: Icon(Icons.workspace_premium_rounded),
              ),
            ),
            SizedBox(height: 16),
            TextField(
              controller: descController,
              decoration: InputDecoration(
                labelText: 'Description',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                prefixIcon: Icon(Icons.description_rounded),
              ),
              maxLines: 3,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('Annuler', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Color(0xFF3B82F6),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: Text('Enregistrer'),
          ),
        ],
      ),
    );

    if (result != true) return;

    try {
      await _workspaceRepo.updateWorkspace(
        workspaceId: workspace.id,
        name: nameController.text.trim(),
        description: descController.text.trim(),
      );

      await _loadWorkspaces();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                Icon(Icons.check_circle, color: Colors.white),
                SizedBox(width: 12),
                Text('Workspace mis à jour'),
              ],
            ),
            backgroundColor: Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur: $e'),
            backgroundColor: Color(0xFFEF4444),
          ),
        );
      }
    }
  }

  void _showWorkspaceDetails(Workspace workspace) async {
    List<String> memberDetails = [];
    for (String uid in workspace.members) {
      final email = await _workspaceRepo.getUserEmailByUid(uid);
      final role = uid == workspace.ownerUid ? 'Propriétaire' : 'Membre';
      memberDetails.add('${email ?? uid} ($role)');
    }

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              padding: EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Color(0xFF8B5CF6).withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(Icons.workspace_premium_rounded, color: Color(0xFF8B5CF6)),
            ),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                workspace.name,
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (workspace.description != null && workspace.description!.isNotEmpty) ...[
              Text('Description', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
              SizedBox(height: 4),
              Text(workspace.description!),
              SizedBox(height: 16),
            ],
            Text('Membres', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
            SizedBox(height: 8),
            ...memberDetails.map((e) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Icon(Icons.person_rounded, size: 16, color: Colors.grey),
                  SizedBox(width: 8),
                  Expanded(child: Text(e, style: TextStyle(fontSize: 14))),
                ],
              ),
            )).toList(),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Fermer'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF1E3A8A),
              Color(0xFFF3F4F6),
            ],
            stops: [0.0, 0.25],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Header
              Padding(
                padding: EdgeInsets.all(20),
                child: Row(
                  children: [
                    IconButton(
                      icon: Icon(Icons.arrow_back_rounded, color: Colors.white),
                      onPressed: () => Navigator.pop(context),
                    ),
                    Expanded(
                      child: Text(
                        'Workspaces',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.refresh_rounded, color: Colors.white),
                      onPressed: _loadWorkspaces,
                    ),
                  ],
                ),
              ),

              // Content
              Expanded(
                child: _loading
                    ? Center(
                        child: CircularProgressIndicator(
                          valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      )
                    : _workspaces.isEmpty
                        ? _buildEmptyState()
                        : RefreshIndicator(
                            onRefresh: _loadWorkspaces,
                            child: ListView.builder(
                              physics: BouncingScrollPhysics(),
                              padding: EdgeInsets.symmetric(horizontal: 20),
                              itemCount: _workspaces.length,
                              itemBuilder: (context, index) {
                                return FadeTransition(
                                  opacity: Tween<double>(begin: 0.0, end: 1.0).animate(
                                    CurvedAnimation(
                                      parent: _animationController,
                                      curve: Interval(
                                        index * 0.1,
                                        1.0,
                                        curve: Curves.easeOut,
                                      ),
                                    ),
                                  ),
                                  child: _buildWorkspaceCard(_workspaces[index]),
                                );
                              },
                            ),
                          ),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final result = await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const CreateWorkspaceScreen()),
          );
          if (result == true) await _loadWorkspaces();
        },
        icon: Icon(Icons.add_rounded),
        label: Text('Nouveau'),
        backgroundColor: Color(0xFF8B5CF6),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: EdgeInsets.all(32),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.folder_open_rounded, size: 80, color: Colors.white),
          ),
          SizedBox(height: 24),
          Text(
            'Aucun workspace',
            style: TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(height: 8),
          Text(
            'Créez votre premier espace de travail',
            style: TextStyle(color: Colors.white70),
          ),
          SizedBox(height: 32),
          ElevatedButton.icon(
            onPressed: () async {
              final result = await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const CreateWorkspaceScreen()),
              );
              if (result == true) await _loadWorkspaces();
            },
            icon: Icon(Icons.add_rounded),
            label: Text('Créer un workspace'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Color(0xFF8B5CF6),
              padding: EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWorkspaceCard(Workspace workspace) {
    final isOwner = workspace.ownerUid == widget.localUserUid;

    return Container(
      margin: EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 15,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => WorkspaceTaskScreen(
                  workspaceId: workspace.id,
                  userUid: widget.localUserUid,
                ),
              ),
            );
          },
          onLongPress: () => _showWorkspaceDetails(workspace),
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Color(0xFF8B5CF6), Color(0xFF3B82F6)],
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(Icons.workspace_premium_rounded, color: Colors.white, size: 24),
                    ),
                    SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            workspace.name,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF1F2937),
                            ),
                          ),
                          if (workspace.description != null && workspace.description!.isNotEmpty)
                            Text(
                              workspace.description!,
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.grey.shade600,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 16),
                Row(
                  children: [
                    _buildInfoChip(
                      Icons.people_rounded,
                      '${workspace.members.length} membres',
                      Color(0xFF10B981),
                    ),
                    SizedBox(width: 8),
                    if (isOwner)
                      _buildInfoChip(
                        Icons.admin_panel_settings_rounded,
                        'Propriétaire',
                        Color(0xFFF59E0B),
                      ),
                    Spacer(),
                    Row(
                      children: [
                        IconButton(
                          icon: Icon(Icons.person_add_rounded, size: 20),
                          color: Color(0xFF3B82F6),
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => InviteMemberScreen(workspaceId: workspace.id),
                            ),
                          ).then((_) => _loadWorkspaces()),
                        ),
                        if (isOwner) ...[
                          IconButton(
                            icon: Icon(Icons.edit_rounded, size: 20),
                            color: Color(0xFFF59E0B),
                            onPressed: () => _editWorkspace(workspace),
                          ),
                          IconButton(
                            icon: Icon(Icons.delete_rounded, size: 20),
                            color: Color(0xFFEF4444),
                            onPressed: () => _deleteWorkspace(workspace),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInfoChip(IconData icon, String label, Color color) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: color),
          SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}