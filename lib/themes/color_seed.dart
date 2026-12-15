// Copyright 2023-2025 BenderBlog Rodriguez and contributors
// Copyright 2025 Traintime PDA authors.
// SPDX-License-Identifier: MPL-2.0

import 'package:flex_color_scheme/flex_color_scheme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:watermeter/themes/default.dart';
import 'package:watermeter/themes/green.dart';
import 'package:watermeter/themes/orange.dart';

/// Colors for the class information card.
const colorList = [
  Colors.red,
  Colors.pink,
  Colors.purple,
  Colors.deepPurple,
  Colors.indigo,
  Colors.blue,
  Colors.lightBlue,
  Colors.cyan,
  Colors.teal,
  Colors.green,
  Colors.lightGreen,
  Colors.lime,
  Colors.yellow,
  Colors.orange,
  Colors.deepOrange,
  Colors.brown,
];

List<FlexSchemeColor> pdaColorScheme = [
  DefaultColor.light,
  DefaultColor.dark,
  FlexScheme.blue.colors(Brightness.light),
  FlexScheme.blue.colors(Brightness.dark),
  FlexScheme.deepPurple.colors(Brightness.light),
  FlexScheme.deepPurple.colors(Brightness.dark),
  GreenColor.light,
  GreenColor.dark,
  OrangeColor.light,
  OrangeColor.dark,
  FlexScheme.pinkM3.colors(Brightness.light),
  FlexScheme.pinkM3.colors(Brightness.dark),
];

enum ColorSeed {
  indigo('default', 0),
  blue('blue', 1),
  deepPurple('deepPurple', 2),
  green('green', 3),
  orange('orange', 4),
  pink('pink', 5),
  dynamic('dynamic', 6);

  const ColorSeed(this.label, this.colorOffset);
  final String label;
  final int colorOffset;
}

/// Colors for class information card which not in this week.
const uselessColor = Colors.grey;

/// Bright mode select
const brightnessModeList = {
  0: ThemeMode.system,
  1: ThemeMode.light,
  2: ThemeMode.dark,
};

enum BrightnessSeed {
  followSetting('follow_setting', 0),
  day('day_mode', 1),
  night('night_mode', 2);

  const BrightnessSeed(this.label, this.brightnessOffset);
  final String label;
  final int brightnessOffset;
}
