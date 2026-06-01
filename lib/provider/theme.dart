import 'package:flutter/material.dart';
import 'package:app/store/preference_service.dart';

class ThemeNotifier with ChangeNotifier {
  ThemeNotifier() {
    _accentColor = Color(PrefService.getInt('theme_color') ?? 0xff21d885);
    updateTheme(PrefService.getString('theme') ?? 'light');
  }

  ThemeType currentTheme = ThemeType.light;
  late ThemeData _currentThemeData;

  void updateTheme([String? theme]) {
    switch (theme) {
      case 'light':
        currentTheme = ThemeType.light;
        break;
      case 'dark':
        currentTheme = ThemeType.dark;
        break;
      case 'black':
        currentTheme = ThemeType.dark;
        break;
    }
    _currentThemeData = ThemeData(
      useMaterial3: true,
      brightness:
          currentTheme == ThemeType.light ? Brightness.light : Brightness.dark,
      scaffoldBackgroundColor: theme == 'black' ? Colors.black : null,
      dialogTheme: DialogThemeData(
        backgroundColor: theme == 'black' ? Colors.black : null,
      ),
      canvasColor: theme == 'black' ? Colors.black : null,
      cardColor: theme == 'black' ? Colors.black : null,
      colorScheme: ColorScheme.fromSeed(
        seedColor: _accentColor,
        brightness: currentTheme == ThemeType.light
            ? Brightness.light
            : Brightness.dark,
      ),
      primaryColor: _accentColor,
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: _accentColor,
      ),
    );
    notifyListeners();
  }

  ThemeData get currentThemeData => _currentThemeData;

  late Color _accentColor;

  Color get accentColor => _accentColor;
  set accentColor(Color color) {
    _accentColor = color;
    updateTheme();
  }
}

enum ThemeType { light, dark }
