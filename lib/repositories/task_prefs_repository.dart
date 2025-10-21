import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/task_model.dart';

class TaskPrefsRepository {
  static const String _tasksKey = 'tasks';

  Future<List<Task>> getAllTasks({String? workspaceId}) async {
    final prefs = await SharedPreferences.getInstance();
    final jsonString = prefs.getString(_tasksKey);
    if (jsonString == null) return [];

    final List decoded = jsonDecode(jsonString);
    List<Task> tasks = decoded.map((e) => Task.fromMap(e)).toList();

    if (workspaceId != null) {
      tasks = tasks.where((t) => t.workspaceId == workspaceId).toList();
    }

    return tasks;
  }

  Future<void> saveTask(Task task) async {
    final prefs = await SharedPreferences.getInstance();
    final tasks = await getAllTasks();

    final index = tasks.indexWhere((t) => t.id == task.id);
    if (index >= 0) {
      tasks[index] = task;
    } else {
      tasks.add(task);
    }

    final jsonList = tasks.map((t) {
      final map = t.toMap();
      map['dueDate'] = t.dueDate?.toIso8601String();
      return map;
    }).toList();

    final jsonString = jsonEncode(jsonList);
    await prefs.setString(_tasksKey, jsonString);
  }

  Future<void> updateTask(Task task) async {
    await saveTask(task);
  }

  Future<void> deleteTask(String id) async {
    final prefs = await SharedPreferences.getInstance();
    final tasks = await getAllTasks();
    tasks.removeWhere((t) => t.id == id);

    final jsonList = tasks.map((t) {
      final map = t.toMap();
      map['dueDate'] = t.dueDate?.toIso8601String();
      return map;
    }).toList();

    final jsonString = jsonEncode(jsonList);
    await prefs.setString(_tasksKey, jsonString);
  }
}
