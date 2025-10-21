import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task_manager_app/main.dart'; // remplace task_manager_app par le nom exact de ton pubspec.yaml

void main() {
  testWidgets('MyApp démarre correctement', (WidgetTester tester) async {
    // Arrange : on lance l'application
    await tester.pumpWidget(const MyApp());

    // Assert : vérifie que le widget principal est présent
    expect(find.byType(MyApp), findsOneWidget);

    // Optionnel : vérifie que la page d'accueil (WelcomeScreen) est affichée
    expect(find.text('Bienvenue'), findsWidgets); // ou un texte visible dans WelcomeScreen
  });
}
