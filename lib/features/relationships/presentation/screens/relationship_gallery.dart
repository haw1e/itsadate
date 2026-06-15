import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../../../../core/providers/supabase_provider.dart';

// Provider para refrescar la galería tras subir una foto
final refreshGalleryProvider = StateProvider<int>((ref) => 0);

class RelationshipGallery extends ConsumerStatefulWidget {
  final int relationshipId;
  final int currentUserId;

  const RelationshipGallery({
    super.key,
    required this.relationshipId,
    required this.currentUserId,
  });

  @override
  ConsumerState<RelationshipGallery> createState() => _RelationshipGalleryState();
}

class _RelationshipGalleryState extends ConsumerState<RelationshipGallery> {
  bool _isLoading = false;

  Future<void> _uploadPhoto() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1080,
      imageQuality: 70, // Reducido para evitar que el texto en Base64 sea demasiado pesado
    );

    if (pickedFile == null) return;

    final descriptionController = TextEditingController();

    if (!mounted) return;

    // Modal para agregar una descripción a la foto antes de subirla
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Agregar Descripción'),
        content: TextField(
          controller: descriptionController,
          decoration: const InputDecoration(
            hintText: 'Escribe algo bonito sobre este recuerdo...',
            border: OutlineInputBorder(),
          ),
          maxLines: 3,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.pink, 
              foregroundColor: Colors.white
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Subir Foto'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() => _isLoading = true);
    final supabase = ref.read(supabaseClientProvider);

    try {
      final bytes = await pickedFile.readAsBytes();
      final base64Image = base64Encode(bytes);
      final imageData = 'data:image/jpeg;base64,$base64Image';

      await supabase.from('relationship_memories').insert({
        'relationship_id': widget.relationshipId,
        'user_id': widget.currentUserId,
        'image_url': imageData,
        'description': descriptionController.text.trim(),
      });

      ref.read(refreshGalleryProvider.notifier).state++;

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('¡Foto subida con éxito!')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error al subir la foto: $e')));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _editDescription(Map<String, dynamic> memory) async {
    final controller = TextEditingController(text: memory['description']?.toString() ?? '');
    
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Editar Descripción'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            hintText: 'Escribe algo bonito sobre este recuerdo...',
            border: OutlineInputBorder(),
          ),
          maxLines: 3,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.pink, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() => _isLoading = true);
    final supabase = ref.read(supabaseClientProvider);

    try {
      await supabase.from('relationship_memories').update({'description': controller.text.trim()}).eq('id', memory['id']);
      ref.read(refreshGalleryProvider.notifier).state++;
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Descripción actualizada con éxito')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error al actualizar: $e')));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _deletePhoto(int memoryId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Eliminar Foto'),
        content: const Text('¿Estás seguro de que deseas eliminar este recuerdo? Esta acción no se puede deshacer.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar', style: TextStyle(color: Colors.grey))),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Eliminar', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold))),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() => _isLoading = true);
    final supabase = ref.read(supabaseClientProvider);

    try {
      await supabase.from('relationship_memories').delete().eq('id', memoryId);
      ref.read(refreshGalleryProvider.notifier).state++;
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Foto eliminada con éxito')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error al eliminar: $e')));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showImageDetails(Map<String, dynamic> memory) {
    showDialog(
      context: context,
      builder: (context) {
        final date = DateTime.parse(memory['created_at']).toLocal();
        final formattedDate = DateFormat('dd \'de\' MMMM, yyyy').format(date);

        return Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              memory['image_url'] != null && memory['image_url'].startsWith('data:image')
                  ? Image.memory(
                      base64Decode(memory['image_url'].split(',').last),
                      fit: BoxFit.cover,
                    )
                  : const SizedBox(height: 200, child: Center(child: Icon(Icons.broken_image, size: 50, color: Colors.grey))),
              
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (memory['description'] != null && memory['description'].toString().isNotEmpty) ...[
                      Text(
                        memory['description'],
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
                      ),
                      const SizedBox(height: 8),
                    ],
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          formattedDate,
                          style: TextStyle(fontSize: 12, color: Colors.grey.shade500, fontStyle: FontStyle.italic),
                        ),
                        if (memory['user_id'] == widget.currentUserId) // Solo el creador puede editar o borrar
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.edit, color: Colors.blue, size: 20),
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                                onPressed: () {
                                  Navigator.pop(context); // Cierra este modal para mostrar el otro
                                  _editDescription(memory);
                                },
                              ),
                              const SizedBox(width: 16),
                              IconButton(
                                icon: const Icon(Icons.delete, color: Colors.red, size: 20),
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                                onPressed: () {
                                  Navigator.pop(context); 
                                  _deletePhoto(memory['id'] as int? ?? 0);
                                },
                              ),
                            ],
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final supabase = ref.watch(supabaseClientProvider);
    final refreshKey = ref.watch(refreshGalleryProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Nuestra Galería 📸', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.pink)),
              _isLoading
                  ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2))
                  : IconButton(
                      icon: const Icon(Icons.add_a_photo, color: Colors.pink),
                      onPressed: _uploadPhoto,
                    ),
            ],
          ),
        ),
        StreamBuilder<List<Map<String, dynamic>>>(
          key: ValueKey('gallery_$refreshKey'),
          stream: supabase.from('relationship_memories').stream(primaryKey: ['id']).eq('relationship_id', widget.relationshipId).order('created_at', ascending: false),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
              return const Padding(padding: EdgeInsets.all(32.0), child: Center(child: CircularProgressIndicator()));
            }
            
            final memories = snapshot.data ?? [];
            
            if (memories.isEmpty) {
              return const Padding(
                padding: EdgeInsets.all(32.0),
                child: Center(child: Text('Aún no tienen fotos.\n¡Sube el primer recuerdo!', textAlign: TextAlign.center, style: TextStyle(color: Colors.grey))),
              );
            }
            
            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(), // Convive perfectamente si la pantalla padre hace scroll
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3, // Tipo Instagram
                crossAxisSpacing: 2,
                mainAxisSpacing: 2,
              ),
              itemCount: memories.length,
              itemBuilder: (context, index) {
                final memory = memories[index];
                final imageUrl = memory['image_url'] as String?;
                return GestureDetector(
                  onTap: () => _showImageDetails(memory),
                  child: imageUrl != null && imageUrl.startsWith('data:image')
                      ? Image.memory(base64Decode(imageUrl.split(',').last), fit: BoxFit.cover)
                      : Container(color: Colors.grey.shade200, child: const Icon(Icons.broken_image, color: Colors.grey)),
                );
              },
            );
          },
        ),
      ],
    );
  }
}