// lib/widgets/task_item.dart
import 'package:flutter/material.dart';

class TaskItem extends StatelessWidget {
  final String title;
  final bool isDone;

  const TaskItem({super.key, required this.title, required this.isDone});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(
        isDone ? Icons.check_circle : Icons.circle_outlined,
        color: isDone ? Colors.green : Colors.grey,
      ),
      title: Text(
        title,
        style: TextStyle(
          decoration: isDone ? TextDecoration.lineThrough : TextDecoration.none,
        ),
      ),
    );
  }
}
