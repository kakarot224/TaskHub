import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task_manager_app/widgets/task_item.dart'; // nom correct

void main() {
  testWidgets('affiche correctement le titre de la tâche', (WidgetTester tester) async {
    // Enveloppe le widget dans MaterialApp
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: TaskItem(title: 'Faire le rapport', isDone: false),
        ),
      ),
    );

    expect(find.text('Faire le rapport'), findsOneWidget);
    expect(find.byIcon(Icons.circle_outlined), findsOneWidget);
  });

  testWidgets('affiche une icône cochée si la tâche est terminée', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: TaskItem(title: 'Envoyer le mail', isDone: true),
        ),
      ),
    );

    expect(find.byIcon(Icons.check_circle), findsOneWidget);
  });
}
