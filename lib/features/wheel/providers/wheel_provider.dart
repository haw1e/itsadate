import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/providers/supabase_provider.dart';
import '../../../core/providers/user_provider.dart';
import '../models/wheel_option.dart';
import 'package:flutter/material.dart';

final wheelsListProvider = StreamProvider<List<WheelConfig>>((ref) {
  final supabase = ref.watch(supabaseClientProvider);
  final relAsync = ref.watch(relationshipProvider);
  
  return relAsync.when(
    data: (rel) {
      if (rel == null) return Stream.value([]);
      final relId = rel['id'];
      
      return supabase
          .from('spinning_wheels')
          .stream(primaryKey: ['id'])
          .eq('relationship_id', relId)
          .order('updated_at', ascending: false)
          .map((data) {
            return data.map((json) => WheelConfig.fromJson(json)).toList();
          });
    },
    loading: () => Stream.value([]),
    error: (_, __) => Stream.value([]),
  );
});

final wheelActionsProvider = Provider((ref) => WheelActions(ref));

class WheelActions {
  final Ref _ref;
  WheelActions(this._ref);

  SupabaseClient get _supabase => _ref.read(supabaseClientProvider);

  Future<int?> _getRelId() async {
    final rel = await _ref.read(relationshipProvider.future);
    return rel?['id'];
  }

  Future<void> createWheel(String title) async {
    final relId = await _getRelId();
    if (relId == null) return;

    final initialOptions = [
      WheelOption(id: '1', label: 'Opción 1', color: Colors.red, weight: 1.0),
      WheelOption(id: '2', label: 'Opción 2', color: Colors.blue, weight: 1.0),
    ];

    await _supabase.from('spinning_wheels').insert({
      'relationship_id': relId,
      'title': title,
      'options': initialOptions.map((e) => e.toJson()).toList(),
    });
    
    // Invalidate the provider to force an immediate refresh
    _ref.invalidate(wheelsListProvider);
  }

  Future<void> updateWheel(WheelConfig config) async {
    await _supabase.from('spinning_wheels').update({
      'title': config.title,
      'options': config.options.map((e) => e.toJson()).toList(),
      'updated_at': DateTime.now().toIso8601String(),
    }).eq('id', config.id);
    
    _ref.invalidate(wheelsListProvider);
  }

  Future<void> deleteWheel(String wheelId) async {
    await _supabase.from('spinning_wheels').delete().eq('id', wheelId);
    _ref.invalidate(wheelsListProvider);
  }

  /// Implements the Weighted Random Choice algorithm
  int pickWinnerIndex(WheelConfig? config) {
    if (config == null || config.options.isEmpty) return -1;

    final options = config.options;
    final totalWeight = options.fold<double>(0, (sum, item) => sum + item.weight);
    
    if (totalWeight <= 0) return Random().nextInt(options.length);

    double randomValue = Random().nextDouble() * totalWeight;
    double cumulativeWeight = 0;

    for (int i = 0; i < options.length; i++) {
      cumulativeWeight += options[i].weight;
      if (randomValue < cumulativeWeight) {
        return i;
      }
    }

    return options.length - 1;
  }
}
