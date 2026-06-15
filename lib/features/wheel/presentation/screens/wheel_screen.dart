import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../providers/wheel_provider.dart';
import '../widgets/spinning_wheel.dart';
import '../widgets/wheel_management_dialog.dart';
import '../../models/wheel_option.dart';

class WheelScreen extends ConsumerStatefulWidget {
  const WheelScreen({super.key});

  @override
  ConsumerState<WheelScreen> createState() => _WheelScreenState();
}

class _WheelScreenState extends ConsumerState<WheelScreen> {
  WheelConfig? _selectedWheel;

  @override
  Widget build(BuildContext context) {
    final wheelsAsync = ref.watch(wheelsListProvider);

    return Scaffold(
      backgroundColor: Colors.pink.shade50,
      appBar: AppBar(
        title: Text(_selectedWheel == null ? 'Mis Ruletas 🎡' : _selectedWheel!.title),
        backgroundColor: Colors.white,
        foregroundColor: Colors.pink,
        elevation: 0,
        leading: _selectedWheel != null 
            ? IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () => setState(() => _selectedWheel = null),
              )
            : null,
        actions: [
          if (_selectedWheel != null)
            IconButton(
              onPressed: () => _openManagement(context, _selectedWheel!),
              icon: const Icon(Icons.settings),
            ),
        ],
      ),
      body: wheelsAsync.when(
        data: (wheels) {
          if (_selectedWheel != null) {
            // Buscamos la versión actualizada de la ruleta seleccionada en la lista que nos llega de Supabase
            // Usamos comparison de ID para encontrarla
            final updatedWheel = wheels.where((w) => w.id.toString() == _selectedWheel!.id.toString()).firstOrNull;
            
            if (updatedWheel != null) {
              // Actualizamos nuestra referencia local para que la UI refleje cambios (nombre, opciones)
              // pero no usamos setState aquí para evitar loops, el build se encarga
              return Center(
                child: SingleChildScrollView(
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: SpinningWheel(config: updatedWheel),
                  ),
                ),
              );
            } else {
              // Si ya no existe (eliminada por nosotros o por la pareja), volvemos al listado
              Future.microtask(() {
                if (mounted && _selectedWheel != null) {
                  setState(() => _selectedWheel = null);
                }
              });
            }
          }

          return _buildWheelList(context, wheels);
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, st) => Center(child: Text('Error: $e')),
      ),
    );
  }

  Widget _buildWheelList(BuildContext context, List<WheelConfig> wheels) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (wheels.isEmpty)
            _buildEmptyState(context)
          else ...[
            const Text(
              'Selecciona una ruleta para jugar:',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.pink),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ...wheels.map((wheel) => _buildWheelButton(wheel)).toList(),
          ],
          if (wheels.length < 4) ...[
            const SizedBox(height: 32),
            ElevatedButton.icon(
              onPressed: () => _openManagement(context, null),
              icon: const Icon(Icons.add),
              label: const Text('Crear Nueva Ruleta'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.pink,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              ),
            ),
          ] else ...[
            const SizedBox(height: 20),
            const Text(
              'Has alcanzado el máximo de 4 ruletas.',
              style: TextStyle(color: Colors.grey, fontStyle: FontStyle.italic),
              textAlign: TextAlign.center,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildWheelButton(WheelConfig wheel) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      child: ElevatedButton(
        onPressed: () => setState(() => _selectedWheel = wheel),
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: Colors.pink,
          padding: const EdgeInsets.all(20),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: Colors.pink.withValues(alpha: 0.2), width: 2),
          ),
          elevation: 2,
        ),
        child: Row(
          children: [
            const Icon(Icons.casino_outlined, size: 28),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                wheel.title,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
            const Icon(Icons.play_arrow, size: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(Icons.casino_outlined, size: 80, color: Colors.pink),
        const SizedBox(height: 24),
        const Text(
          '¡Crea tu primera ruleta!',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.pink),
        ),
        const SizedBox(height: 12),
        const Text(
          'Puedes tener hasta 4 ruletas diferentes.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.grey),
        ),
      ],
    );
  }

  void _openManagement(BuildContext context, WheelConfig? config) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => WheelManagementDialog(existingConfig: config),
        fullscreenDialog: true,
      ),
    );
    // No necesitamos hacer nada aquí porque el StreamProvider se encarga de la reactividad,
    // pero el invalidate que añadimos en WheelActions forzará que el Stream mande datos nuevos.
  }
}
