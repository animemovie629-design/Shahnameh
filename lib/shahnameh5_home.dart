// ============================================================================
// شاهنامه نسخه ۵ — پوستهٔ برنامه: داشبورد خانه + نوار ناوبری پایین +
// انتخاب دوره + دستیارهای دسته‌بندی دانشنامه
// ============================================================================
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'main.dart';
import 'shahnameh5_data.dart';
import 'shahnameh5_kids.dart';
import 'shahnameh5_map.dart';

// ---------------------------------------------------------------------------
// پوستهٔ برنامه: داشبورد + نوار ناوبری پایین (خانه/دانشنامه/کودکان/نقشه)
// داده‌ها یک‌بار در همین‌جا بار می‌شوند و به همهٔ برگه‌ها می‌رسند.
// ---------------------------------------------------------------------------
class AppShell extends StatefulWidget {
  final ReaderSettings settings;
  final ValueChanged<ReaderSettings> onSettingsChanged;

  const AppShell({
    super.key,
    required this.settings,
    required this.onSettingsChanged,
  });