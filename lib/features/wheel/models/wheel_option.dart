import 'package:flutter/material.dart';

class WheelOption {
  final String id;
  final String label;
  final Color color;
  final double weight; // Percentage or relative weight

  WheelOption({
    required this.id,
    required this.label,
    required this.color,
    this.weight = 1.0,
  });

  WheelOption copyWith({
    String? label,
    Color? color,
    double? weight,
  }) {
    return WheelOption(
      id: id,
      label: label ?? this.label,
      color: color ?? this.color,
      weight: weight ?? this.weight,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'label': label,
    'color': color.toARGB32(),
    'weight': weight,
  };

  factory WheelOption.fromJson(Map<String, dynamic> json) => WheelOption(
    id: json['id'],
    label: json['label'],
    color: Color(json['color']),
    weight: json['weight'].toDouble(),
  );
}

class WheelConfig {
  final String id;
  final String title;
  final List<WheelOption> options;

  WheelConfig({
    required this.id,
    required this.title,
    required this.options,
  });

  WheelConfig copyWith({
    String? id,
    String? title,
    List<WheelOption>? options,
  }) {
    return WheelConfig(
      id: id ?? this.id,
      title: title ?? this.title,
      options: options ?? this.options,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'options': options.map((e) => e.toJson()).toList(),
  };

  factory WheelConfig.fromJson(Map<String, dynamic> json) => WheelConfig(
    id: json['id'].toString(),
    title: json['title'],
    options: (json['options'] as List).map((e) => WheelOption.fromJson(e)).toList(),
  );
}
