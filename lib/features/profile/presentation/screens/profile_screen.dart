import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/providers/supabase_provider.dart';
import '../../../../core/providers/user_provider.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _nameController = TextEditingController();
  bool _isLoading = false;
  bool _isInitialized = false;

  Future<void> _updateProfile(int userId) async {
    if (_nameController.text.trim().isEmpty) return;

    setState(() => _isLoading = true);
    final supabase = ref.read(supabaseClientProvider);

    try {
      await supabase
          .from('users')
          .update({'name': _nameController.text.trim()})
          .eq('id', userId);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Perfil actualizado')));
        ref.invalidate(customUserProvider);
        context.pop();
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _pickImage(int userId) async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery, maxWidth: 800, imageQuality: 85);
    
    if (pickedFile == null) return;
    
    setState(() => _isLoading = true);
    final supabase = ref.read(supabaseClientProvider);

    try {
      final bytes = await pickedFile.readAsBytes();
      final base64Image = base64Encode(bytes);
      final avatarData = 'data:image/jpeg;base64,$base64Image';

      await supabase
          .from('users')
          .update({'avatar_url': avatarData})
          .eq('id', userId);

      ref.invalidate(customUserProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Foto actualizada')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Error al subir foto. Asegúrate de tener la columna avatar_url')));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final userAsync = ref.watch(customUserProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Mi Cuenta')),
      body: userAsync.when(
        data: (user) {
          if (user == null) return const Center(child: Text('Error cargando perfil'));
          
          if (!_isInitialized) {
            _nameController.text = user['name'] ?? '';
            _isInitialized = true;
          }

          final avatarUrl = user['avatar_url'] as String?;

          return Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: GestureDetector(
                    onTap: () => _pickImage(user['id']),
                    child: CircleAvatar(
                      radius: 50,
                      backgroundColor: Colors.pink.shade100,
                      backgroundImage: avatarUrl != null && avatarUrl.startsWith('data:image')
                          ? MemoryImage(base64Decode(avatarUrl.split(',').last))
                          : null,
                      child: avatarUrl == null ? const Icon(Icons.add_a_photo, size: 50, color: Colors.pink) : null,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                const Center(child: Text('Toca la imagen para cambiarla', style: TextStyle(fontSize: 12, color: Colors.grey))),
                const SizedBox(height: 20),
                Text('Email: ${user['email']}', style: const TextStyle(fontSize: 16, color: Colors.grey)),
                const SizedBox(height: 20),
                TextField(
                  controller: _nameController,
                  decoration: const InputDecoration(labelText: 'Nombre'),
                ),
                const SizedBox(height: 30),
                _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : ElevatedButton.icon(
                        onPressed: () => _updateProfile(user['id']),
                        icon: const Icon(Icons.save),
                        label: const Text('Guardar Cambios'),
                      ),
              ],
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, st) => Center(child: Text('Error: $e')),
      ),
    );
  }
}
