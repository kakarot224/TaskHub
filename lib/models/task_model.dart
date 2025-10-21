import 'package:cloud_firestore/cloud_firestore.dart';

class Task {
  final String id;
  final String workspaceId;
  final String title;
  final String description;
  final String assignedTo;
  final String status;
  final DateTime? dueDate;
  final bool completed;

  Task({
    required this.id,
    required this.workspaceId,
    required this.title,
    required this.description,
    required this.assignedTo,
    required this.status,
    this.dueDate,
    this.completed = false,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'workspaceId': workspaceId,
      'title': title,
      'description': description,
      'assignedTo': assignedTo,
      'status': status,
      'dueDate': dueDate?.toIso8601String(),
      'completed': completed,
    };
  }

  factory Task.fromMap(Map<String, dynamic> map, {String? fallbackId}) {
    DateTime? parsedDueDate;
    final dueDateValue = map['dueDate'];

    if (dueDateValue is Timestamp) {
      parsedDueDate = dueDateValue.toDate();
    } else if (dueDateValue is String) {
      parsedDueDate = DateTime.tryParse(dueDateValue);
    } else if (dueDateValue is int) {
      parsedDueDate = DateTime.fromMillisecondsSinceEpoch(dueDateValue);
    }

    return Task(
      id: map['id'] ?? fallbackId ?? '',
      workspaceId: map['workspaceId'] ?? '',
      title: map['title'] ?? '',
      description: map['description'] ?? '',
      assignedTo: map['assignedTo'] ?? '',
      status: map['status'] ?? 'todo',
      dueDate: parsedDueDate,
      completed: map['completed'] ?? false,
    );
  }

  Task copyWith({
    String? id,
    String? workspaceId,
    String? title,
    String? description,
    String? assignedTo,
    String? status,
    DateTime? dueDate,
    bool? completed,
  }) {
    return Task(
      id: id ?? this.id,
      workspaceId: workspaceId ?? this.workspaceId,
      title: title ?? this.title,
      description: description ?? this.description,
      assignedTo: assignedTo ?? this.assignedTo,
      status: status ?? this.status,
      dueDate: dueDate ?? this.dueDate,
      completed: completed ?? this.completed,
    );
  }
}
