import 'package:flutter/material.dart';
import '../models/task_model.dart';
import '../repositories/task_prefs_repository.dart';
import '../repositories/task_sync_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class WorkspaceTaskScreen extends StatefulWidget {
  final String workspaceId;
  final String userUid;

  const WorkspaceTaskScreen({
    super.key,
    required this.workspaceId,
    required this.userUid,
  });

  @override
  State<WorkspaceTaskScreen> createState() => _WorkspaceTaskScreenState();
}

class _WorkspaceTaskScreenState extends State<WorkspaceTaskScreen> with SingleTickerProviderStateMixin {
  bool _loading = true;
  List<Task> _tasks = [];

  late final TaskPrefsRepository _localRepo;
  late final TaskSyncService _syncService;
  late AnimationController _animationController;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _localRepo = TaskPrefsRepository();
    _syncService = TaskSyncService(
      firestore: FirebaseFirestore.instance,
      userId: widget.userUid,
      workspaceId: widget.workspaceId,
      localRepository: _localRepo,
    );

    _loadTasks();

    FirebaseFirestore.instance
        .collection('workspaces')
        .doc(widget.workspaceId)
        .collection('tasks')
        .snapshots()
        .listen((snapshot) async {
      await _syncService.syncTasksFromFirestoreToLocal();
      await _loadTasks();
    });
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _loadTasks() async {
    if (!mounted) return;
    setState(() => _loading = true);
    final tasks = await _localRepo.getAllTasks(workspaceId: widget.workspaceId);
    tasks.sort((a, b) {
      final da = a.dueDate;
      final db = b.dueDate;
      if (da == null && db == null) return b.id.compareTo(a.id);
      if (da == null) return 1;
      if (db == null) return -1;
      return da.compareTo(db);
    });
    if (!mounted) return;
    setState(() {
      _tasks = tasks;
      _loading = false;
    });
    _animationController.forward(from: 0);
  }

  // ✅ NOUVEAU: Fonction pour modifier une tâche
  Future<void> _editTask(Task task) async {
    final titleController = TextEditingController(text: task.title);
    final descController = TextEditingController(text: task.description);
    final assignedToController = TextEditingController(text: task.assignedTo);
    DateTime? dueDate = task.dueDate;

    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (dialogContext) {
        return StatefulBuilder(builder: (context, setDialogState) {
          return Container(
            height: MediaQuery.of(context).size.height * 0.85,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(30),
                topRight: Radius.circular(30),
              ),
            ),
            child: Column(
              children: [
                // Handle bar
                Container(
                  margin: EdgeInsets.only(top: 12),
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                SizedBox(height: 20),

                // Header
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 24),
                  child: Row(
                    children: [
                      Container(
                        padding: EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Color(0xFF10B981), Color(0xFF3B82F6)],
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(Icons.edit_rounded, color: Colors.white),
                      ),
                      SizedBox(width: 16),
                      Text(
                        'Modifier la tâche',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1F2937),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 24),

                // Form
                Expanded(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildLabel('Titre *'),
                        TextField(
                          controller: titleController,
                          decoration: _buildInputDecoration('Ex: Préparer la présentation', Icons.title_rounded),
                        ),
                        SizedBox(height: 20),

                        _buildLabel('Description'),
                        TextField(
                          controller: descController,
                          decoration: _buildInputDecoration('Détails de la tâche...', Icons.description_rounded),
                          maxLines: 3,
                        ),
                        SizedBox(height: 20),

                        _buildLabel('Assigné à'),
                        TextField(
                          controller: assignedToController,
                          decoration: _buildInputDecoration('Noms séparés par des virgules', Icons.person_rounded),
                        ),
                        SizedBox(height: 20),

                        _buildLabel('Échéance'),
                        InkWell(
                          onTap: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: dueDate ?? DateTime.now(),
                              firstDate: DateTime(2000),
                              lastDate: DateTime(2100),
                              builder: (context, child) {
                                return Theme(
                                  data: Theme.of(context).copyWith(
                                    colorScheme: ColorScheme.light(
                                      primary: Color(0xFF3B82F6),
                                    ),
                                  ),
                                  child: child!,
                                );
                              },
                            );
                            if (picked != null) {
                              setDialogState(() => dueDate = picked);
                            }
                          },
                          child: Container(
                            padding: EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade50,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.grey.shade300),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.calendar_today_rounded, color: Color(0xFF3B82F6)),
                                SizedBox(width: 12),
                                Text(
                                  dueDate != null
                                      ? '${dueDate!.day}/${dueDate!.month}/${dueDate!.year}'
                                      : 'Sélectionner une date',
                                  style: TextStyle(
                                    color: dueDate != null ? Color(0xFF1F2937) : Colors.grey.shade600,
                                  ),
                                ),
                                if (dueDate != null) ...[
                                  Spacer(),
                                  IconButton(
                                    icon: Icon(Icons.close, size: 20),
                                    onPressed: () => setDialogState(() => dueDate = null),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        SizedBox(height: 32),
                      ],
                    ),
                  ),
                ),

                // Buttons
                Container(
                  padding: EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 10,
                        offset: Offset(0, -5),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(dialogContext, false),
                          style: OutlinedButton.styleFrom(
                            padding: EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            side: BorderSide(color: Colors.grey.shade300),
                          ),
                          child: Text('Annuler', style: TextStyle(color: Colors.grey.shade700)),
                        ),
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [Color(0xFF10B981), Color(0xFF3B82F6)],
                            ),
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: Color(0xFF10B981).withOpacity(0.4),
                                blurRadius: 12,
                                offset: Offset(0, 6),
                              ),
                            ],
                          ),
                          child: ElevatedButton.icon(
                            onPressed: () async {
                              final title = titleController.text.trim();
                              if (title.isEmpty) return;

                              Navigator.pop(dialogContext, true);

                              final updatedTask = task.copyWith(
                                title: title,
                                description: descController.text.trim(),
                                assignedTo: assignedToController.text.trim(),
                                dueDate: dueDate,
                              );
                              
                              await _localRepo.updateTask(updatedTask);
                              await _syncService.saveTaskToFirestore(updatedTask);
                              await _loadTasks();
                            },
                            icon: Icon(Icons.save_rounded),
                            label: Text('Enregistrer'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.transparent,
                              shadowColor: Colors.transparent,
                              padding: EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        });
      },
    );

    if (result == true) {
      await _loadTasks();
    }
  }

  void _showAddTaskDialog() {
    final titleController = TextEditingController();
    final descController = TextEditingController();
    final assignedToController = TextEditingController();
    DateTime? dueDate;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (dialogContext) {
        return StatefulBuilder(builder: (context, setDialogState) {
          return Container(
            height: MediaQuery.of(context).size.height * 0.85,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(30),
                topRight: Radius.circular(30),
              ),
            ),
            child: Column(
              children: [
                // Handle bar
                Container(
                  margin: EdgeInsets.only(top: 12),
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                SizedBox(height: 20),

                // Header
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 24),
                  child: Row(
                    children: [
                      Container(
                        padding: EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Color(0xFF10B981), Color(0xFF3B82F6)],
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(Icons.add_task_rounded, color: Colors.white),
                      ),
                      SizedBox(width: 16),
                      Text(
                        'Nouvelle tâche',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1F2937),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 24),

                // Form
                Expanded(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildLabel('Titre *'),
                        TextField(
                          controller: titleController,
                          decoration: _buildInputDecoration('Ex: Préparer la présentation', Icons.title_rounded),
                        ),
                        SizedBox(height: 20),

                        _buildLabel('Description'),
                        TextField(
                          controller: descController,
                          decoration: _buildInputDecoration('Détails de la tâche...', Icons.description_rounded),
                          maxLines: 3,
                        ),
                        SizedBox(height: 20),

                        _buildLabel('Assigné à'),
                        TextField(
                          controller: assignedToController,
                          decoration: _buildInputDecoration('Noms séparés par des virgules', Icons.person_rounded),
                        ),
                        SizedBox(height: 20),

                        _buildLabel('Échéance'),
                        InkWell(
                          onTap: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: dueDate ?? DateTime.now(),
                              firstDate: DateTime(2000),
                              lastDate: DateTime(2100),
                              builder: (context, child) {
                                return Theme(
                                  data: Theme.of(context).copyWith(
                                    colorScheme: ColorScheme.light(
                                      primary: Color(0xFF3B82F6),
                                    ),
                                  ),
                                  child: child!,
                                );
                              },
                            );
                            if (picked != null) {
                              setDialogState(() => dueDate = picked);
                            }
                          },
                          child: Container(
                            padding: EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade50,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.grey.shade300),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.calendar_today_rounded, color: Color(0xFF3B82F6)),
                                SizedBox(width: 12),
                                Text(
                                  dueDate != null
                                      ? '${dueDate!.day}/${dueDate!.month}/${dueDate!.year}'
                                      : 'Sélectionner une date',
                                  style: TextStyle(
                                    color: dueDate != null ? Color(0xFF1F2937) : Colors.grey.shade600,
                                  ),
                                ),
                                if (dueDate != null) ...[
                                  Spacer(),
                                  IconButton(
                                    icon: Icon(Icons.close, size: 20),
                                    onPressed: () => setDialogState(() => dueDate = null),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        SizedBox(height: 32),
                      ],
                    ),
                  ),
                ),

                // Buttons
                Container(
                  padding: EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 10,
                        offset: Offset(0, -5),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(dialogContext),
                          style: OutlinedButton.styleFrom(
                            padding: EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            side: BorderSide(color: Colors.grey.shade300),
                          ),
                          child: Text('Annuler', style: TextStyle(color: Colors.grey.shade700)),
                        ),
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [Color(0xFF10B981), Color(0xFF3B82F6)],
                            ),
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: Color(0xFF10B981).withOpacity(0.4),
                                blurRadius: 12,
                                offset: Offset(0, 6),
                              ),
                            ],
                          ),
                          child: ElevatedButton.icon(
                            onPressed: () async {
                              final title = titleController.text.trim();
                              if (title.isEmpty) return;

                              Navigator.pop(dialogContext);

                              final task = Task(
                                id: DateTime.now().millisecondsSinceEpoch.toString(),
                                title: title,
                                description: descController.text.trim(),
                                assignedTo: assignedToController.text.trim(),
                                workspaceId: widget.workspaceId,
                                status: 'à faire',
                                dueDate: dueDate,
                              );
                              await _localRepo.saveTask(task);
                              await _syncService.saveTaskToFirestore(task);
                              await _loadTasks();
                            },
                            icon: Icon(Icons.add_rounded),
                            label: Text('Créer la tâche'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.transparent,
                              shadowColor: Colors.transparent,
                              padding: EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        });
      },
    );
  }

  InputDecoration _buildInputDecoration(String hint, IconData icon) {
    return InputDecoration(
      hintText: hint,
      prefixIcon: Icon(icon, color: Color(0xFF3B82F6)),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Color(0xFF3B82F6), width: 2),
      ),
      filled: true,
      fillColor: Colors.grey.shade50,
    );
  }

  Widget _buildLabel(String text) {
    return Padding(
      padding: EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 14,
          color: Color(0xFF374151),
        ),
      ),
    );
  }

  Future<void> _toggleCompleted(Task task) async {
    final updated = task.copyWith(
        completed: !task.completed,
        status: !task.completed ? 'terminé' : 'à faire');
    await _localRepo.updateTask(updated);
    await _syncService.saveTaskToFirestore(updated);
    await _loadTasks();
  }

  Future<void> _deleteTask(Task task) async {
    await _localRepo.deleteTask(task.id);
    await _syncService.deleteTaskFromFirestore(task.id);
    await _loadTasks();
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'en cours':
        return Color(0xFFF59E0B);
      case 'terminé':
        return Color(0xFF10B981);
      default:
        return Color(0xFF3B82F6);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        body: Center(
          child: CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF3B82F6)),
          ),
        ),
      );
    }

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
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Tâches',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '${_tasks.length} tâche(s)',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // Content
              Expanded(
                child: _tasks.isEmpty
                    ? _buildEmptyState()
                    : ListView.builder(
                        physics: BouncingScrollPhysics(),
                        padding: EdgeInsets.symmetric(horizontal: 20),
                        itemCount: _tasks.length,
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
                            child: _buildTaskCard(_tasks[index]),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddTaskDialog,
        icon: Icon(Icons.add_rounded),
        label: Text('Nouvelle tâche'),
        backgroundColor: Color(0xFF10B981),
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
            child: Icon(Icons.task_alt_rounded, size: 80, color: Colors.white),
          ),
          SizedBox(height: 24),
          Text(
            'Aucune tâche',
            style: TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(height: 8),
          Text(
            'Créez votre première tâche',
            style: TextStyle(color: Colors.white70),
          ),
        ],
      ),
    );
  }

  Widget _buildTaskCard(Task task) {
    final statusColor = _getStatusColor(task.status);
    final isOverdue = task.dueDate != null && task.dueDate!.isBefore(DateTime.now()) && !task.completed;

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
          onTap: () {},
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    // Checkbox
                    GestureDetector(
                      onTap: () => _toggleCompleted(task),
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: task.completed ? Color(0xFF10B981) : Colors.transparent,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: task.completed ? Color(0xFF10B981) : Colors.grey.shade300,
                            width: 2,
                          ),
                        ),
                        child: task.completed
                            ? Icon(Icons.check_rounded, color: Colors.white, size: 18)
                            : null,
                      ),
                    ),
                    SizedBox(width: 12),

                    // Title
                    Expanded(
                      child: Text(
                        task.title,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: task.completed ? Colors.grey : Color(0xFF1F2937),
                          decoration: task.completed ? TextDecoration.lineThrough : null,
                        ),
                      ),
                    ),

                    // Menu ✅ MODIFIÉ: Modifier + Supprimer CÔTÉ À CÔTÉ
                    PopupMenuButton<String>(
                      icon: Icon(Icons.more_vert_rounded, color: Colors.grey.shade600),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      onSelected: (value) {
                        if (value == 'edit') {
                          _editTask(task);
                        } else if (value == 'delete') {
                          _deleteTask(task);
                        } else {
                          final updated = task.copyWith(status: value, completed: value == 'terminé');
                          _localRepo.updateTask(updated);
                          _syncService.saveTaskToFirestore(updated);
                          _loadTasks();
                        }
                      },
                      itemBuilder: (context) => [
                        PopupMenuItem(
                          value: 'à faire',
                          child: Row(
                            children: [
                              Container(
                                width: 12,
                                height: 12,
                                decoration: BoxDecoration(
                                  color: Color(0xFF3B82F6),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              SizedBox(width: 12),
                              Text('À faire'),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'en cours',
                          child: Row(
                            children: [
                              Container(
                                width: 12,
                                height: 12,
                                decoration: BoxDecoration(
                                  color: Color(0xFFF59E0B),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              SizedBox(width: 12),
                              Text('En cours'),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'terminé',
                          child: Row(
                            children: [
                              Container(
                                width: 12,
                                height: 12,
                                decoration: BoxDecoration(
                                  color: Color(0xFF10B981),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              SizedBox(width: 12),
                              Text('Terminé'),
                            ],
                          ),
                        ),
                        PopupMenuDivider(),
                        // ✅ MODIFIER CÔTÉ À CÔTÉ AVEC SUPPRIMER
                        PopupMenuItem(
                          value: 'edit',
                          child: Row(
                            children: [
                              Icon(Icons.edit_rounded, color: Color(0xFFF59E0B), size: 20),
                              SizedBox(width: 12),
                              Text('Modifier', style: TextStyle(color: Color(0xFFF59E0B))),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'delete',
                          child: Row(
                            children: [
                              Icon(Icons.delete_rounded, color: Color(0xFFEF4444), size: 20),
                              SizedBox(width: 12),
                              Text('Supprimer', style: TextStyle(color: Color(0xFFEF4444))),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),

                if (task.description.isNotEmpty) ...[
                  SizedBox(height: 12),
                  Text(
                    task.description,
                    style: TextStyle(
                      color: Colors.grey.shade600,
                      fontSize: 14,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],

                SizedBox(height: 12),

                // Badges
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    // Status badge
                    Container(
                      padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: statusColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: statusColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                          SizedBox(width: 6),
                          Text(
                            task.status,
                            style: TextStyle(
                              color: statusColor,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Due date badge
                    if (task.dueDate != null)
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: isOverdue
                              ? Color(0xFFEF4444).withOpacity(0.1)
                              : Color(0xFF3B82F6).withOpacity(0.1),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isOverdue ? Icons.warning_rounded : Icons.calendar_today_rounded,
                              size: 14,
                              color: isOverdue ? Color(0xFFEF4444) : Color(0xFF3B82F6),
                            ),
                            SizedBox(width: 6),
                            Text(
                              '${task.dueDate!.day}/${task.dueDate!.month}/${task.dueDate!.year}',
                              style: TextStyle(
                                color: isOverdue ? Color(0xFFEF4444) : Color(0xFF3B82F6),
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),

                    // Assigned badge
                    if (task.assignedTo.isNotEmpty)
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: Color(0xFF8B5CF6).withOpacity(0.1),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.person_rounded, size: 14, color: Color(0xFF8B5CF6)),
                            SizedBox(width: 6),
                            Text(
                              task.assignedTo,
                              style: TextStyle(
                                color: Color(0xFF8B5CF6),
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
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
}