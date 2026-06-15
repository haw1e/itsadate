import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../models/wheel_option.dart';
import '../../providers/wheel_provider.dart';

class WheelManagementDialog extends ConsumerStatefulWidget {
  final WheelConfig? existingConfig;

  const WheelManagementDialog({super.key, this.existingConfig});

  @override
  ConsumerState<WheelManagementDialog> createState() => _WheelManagementDialogState();
}

class _WheelManagementDialogState extends ConsumerState<WheelManagementDialog> {
  late TextEditingController _titleController;
  late List<WheelOption> _options;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.existingConfig?.title ?? 'Premios de hoy');
    _options = widget.existingConfig?.options != null 
        ? List.from(widget.existingConfig!.options)
        : [
            WheelOption(id: '1', label: 'Opción 1', color: Colors.red, weight: 1.0),
            WheelOption(id: '2', label: 'Opción 2', color: Colors.blue, weight: 1.0),
          ];
  }

  bool _isSaving = false;

  void _addOption() {
    setState(() {
      final id = DateTime.now().millisecondsSinceEpoch.toString();
      final colors = [Colors.red, Colors.blue, Colors.green, Colors.orange, Colors.purple, Colors.teal, Colors.pink];
      final color = colors[_options.length % colors.length];
      _options.add(WheelOption(id: id, label: 'Nueva Opción', color: color, weight: 1.0));
    });
  }

  void _removeOption(int index) {
    if (_options.length <= 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('La ruleta debe tener al menos 2 opciones')),
      );
      return;
    }
    setState(() => _options.removeAt(index));
  }

  void _save() async {
    if (_titleController.text.isEmpty || _isSaving) return;
    
    setState(() => _isSaving = true);
    
    try {
      final actions = ref.read(wheelActionsProvider);
      
      if (widget.existingConfig == null) {
        await actions.createWheel(_titleController.text);
      } else {
        final config = widget.existingConfig!.copyWith(
          title: _titleController.text,
          options: _options,
        );
        await actions.updateWheel(config);
      }
      
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error al guardar: $e')));
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existingConfig == null ? 'Crear Ruleta' : 'Editar Ruleta'),
        actions: [
          _isSaving 
            ? const Center(child: Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))))
            : IconButton(onPressed: _save, icon: const Icon(Icons.check)),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _titleController,
              enabled: !_isSaving,
              decoration: const InputDecoration(
                labelText: 'Nombre de la Ruleta',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Opciones', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                ElevatedButton.icon(
                  onPressed: _isSaving ? null : _addOption,
                  icon: const Icon(Icons.add),
                  label: const Text('Agregar'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _options.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final option = _options[index];
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(8.0),
                    child: Row(
                      children: [
                        GestureDetector(
                          onTap: _isSaving ? null : () => _pickColor(index),
                          child: CircleAvatar(backgroundColor: option.color, radius: 15),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 3,
                          child: TextField(
                            enabled: !_isSaving,
                            onChanged: (val) => _options[index] = option.copyWith(label: val),
                            decoration: const InputDecoration(hintText: 'Nombre', isDense: true),
                            controller: TextEditingController(text: option.label)..selection = TextSelection.collapsed(offset: option.label.length),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 1,
                          child: TextField(
                            enabled: !_isSaving,
                            onChanged: (val) {
                              final weight = double.tryParse(val) ?? 1.0;
                              _options[index] = option.copyWith(weight: weight);
                            },
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(hintText: 'Peso', isDense: true, helperText: 'Peso'),
                            controller: TextEditingController(text: option.weight.toString())..selection = TextSelection.collapsed(offset: option.weight.toString().length),
                          ),
                        ),
                        IconButton(
                          onPressed: _isSaving ? null : () => _removeOption(index),
                          icon: const Icon(Icons.delete, color: Colors.red),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            if (widget.existingConfig != null) ...[
              const SizedBox(height: 32),
              OutlinedButton.icon(
                onPressed: _isSaving ? null : () async {
                  final confirm = await showDialog<bool>(
                    context: context,
                    builder: (context) => AlertDialog(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                      title: const Column(
                        children: [
                          Icon(Icons.heart_broken, color: Color.fromARGB(255, 244, 54, 149), size: 50),
                          SizedBox(height: 10),
                          Text('¿Eliminar Ruleta?', textAlign: TextAlign.center),
                        ],
                      ),
                      content: const Text(
                        'Esta acción no se puede deshacer. ¿Estás seguro de que quieres borrar esta ruleta?',
                        textAlign: TextAlign.center,
                      ),
                      actionsAlignment: MainAxisAlignment.spaceEvenly,
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: const Text('Cancelar', style: TextStyle(color: Colors.grey)),
                        ),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.red,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          onPressed: () => Navigator.pop(context, true),
                          child: const Text('Sí, eliminar'),
                        ),
                      ],
                    ),
                  );

                  if (confirm == true) {
                    setState(() => _isSaving = true);
                    try {
                      await ref.read(wheelActionsProvider).deleteWheel(widget.existingConfig!.id);
                      if (mounted) Navigator.pop(context);
                    } catch (e) {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Error al eliminar: $e')),
                        );
                        setState(() => _isSaving = false);
                      }
                    }
                  }
                },
                icon: const Icon(Icons.delete_forever),
                label: const Text('Eliminar Ruleta'),
                style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
              ),
            ]
          ],
        ),
      ),
    );
  }

  void _pickColor(int index) {
    final colors = [Colors.red, Colors.blue, Colors.green, Colors.orange, Colors.purple, Colors.teal, Colors.pink, Colors.amber, Colors.indigo];
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Seleccionar Color'),
        content: Wrap(
          spacing: 10,
          runSpacing: 10,
          children: colors.map((c) => GestureDetector(
            onTap: () {
              setState(() => _options[index] = _options[index].copyWith(color: c));
              Navigator.pop(context);
            },
            child: CircleAvatar(backgroundColor: c),
          )).toList(),
        ),
      ),
    );
  }
}
