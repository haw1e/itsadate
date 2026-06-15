import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/providers/supabase_provider.dart';
import '../../../../core/providers/user_provider.dart';
import 'relationship_gallery.dart';
import 'saved_places_widget.dart';

class RelationshipScreen extends ConsumerStatefulWidget {
  const RelationshipScreen({super.key});

  @override
  ConsumerState<RelationshipScreen> createState() => _RelationshipScreenState();
}

class _RelationshipScreenState extends ConsumerState<RelationshipScreen> {
  final _emailController = TextEditingController();
  bool _isLoading = false;
  int _selectedIndex = 0;

  Future<void> _sendInvite(int myUserId) async {
    if (_emailController.text.isEmpty) return;

    setState(() => _isLoading = true);
    final supabase = ref.read(supabaseClientProvider);

    try {
      // Find user by email
      final partner = await supabase
          .from('users')
          .select()
          .eq('email', _emailController.text.trim())
          .maybeSingle();

      if (partner == null) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Usuario no encontrado')));
        return;
      }

      final partnerId = partner['id'];

      if (partnerId == myUserId) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No puedes invitarte a ti mismo')));
        return;
      }

      // Create relationship
      await supabase.from('relationships').insert({
        'user1_id': myUserId,
        'user2_id': partnerId,
        'status': 'pending',
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Invitación enviada')));
        ref.invalidate(relationshipProvider);
        context.pop();
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _acceptInvite(int relId) async {
    setState(() => _isLoading = true);
    final supabase = ref.read(supabaseClientProvider);
    try {
      await supabase
          .from('relationships')
          .update({'status': 'accepted'})
          .eq('id', relId);
          
      ref.invalidate(relationshipProvider);
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _breakUp(int relId) async {
    setState(() => _isLoading = true);
    final supabase = ref.read(supabaseClientProvider);
    try {
      await supabase
          .from('relationships')
          .delete()
          .eq('id', relId);
          
      ref.invalidate(relationshipProvider);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final userAsync = ref.watch(customUserProvider);
    final relAsync = ref.watch(relationshipProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Tu Pareja')),
      body: userAsync.when(
        data: (user) {
          if (user == null) return const Center(child: Text('Error cargando usuario'));
          final myUserId = user['id'] as int? ?? 0;

          return relAsync.when(
            data: (rel) {
              if (rel == null) {
                // No relationship, can send invite
                return Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text('No tienes una relación vinculada.'),
                      const SizedBox(height: 20),
                      TextField(
                        controller: _emailController,
                        decoration: const InputDecoration(
                          labelText: 'Email de tu pareja',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 20),
                      _isLoading 
                          ? const CircularProgressIndicator()
                          : ElevatedButton(
                              onPressed: () => _sendInvite(myUserId),
                              child: const Text('Enviar Invitación'),
                            )
                    ],
                  ),
                );
              }

              // There is a relationship
              final isPending = rel['status'] == 'pending';
              final amIUser1 = rel['user1_id'] == myUserId;
              
              final partner = amIUser1 ? rel['user2'] : rel['user1'];
              final partnerName = partner != null ? partner['name'] : 'tu pareja';
              final currentUser = amIUser1 ? rel['user1'] : rel['user2'];

              Widget avatar(Map<String, dynamic>? usr) {
                final url = usr?['avatar_url'] as String?;
                if (url != null && url.startsWith('data:image')) {
                  return CircleAvatar(
                    radius: 40,
                    backgroundImage: MemoryImage(base64Decode(url.split(',').last)),
                  );
                }
                return const CircleAvatar(
                  radius: 40,
                  backgroundColor: Colors.pink,
                  child: Icon(Icons.person, size: 40, color: Colors.white),
                );
              }

              if (isPending) {
                if (amIUser1) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.mark_email_read, color: Colors.pink, size: 80),
                        const SizedBox(height: 20),
                        Text('Esperando a que $partnerName acepte la invitación...', textAlign: TextAlign.center, style: const TextStyle(fontSize: 18)),
                      ],
                    ),
                  );
                } else {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.favorite_border, color: Colors.pink, size: 80),
                        const SizedBox(height: 20),
                        Text('¡$partnerName te ha enviado una invitación de pareja!', textAlign: TextAlign.center, style: const TextStyle(fontSize: 18)),
                        const SizedBox(height: 30),
                         _isLoading 
                          ? const CircularProgressIndicator()
                          : ElevatedButton.icon(
                              onPressed: () => _acceptInvite(rel['id'] as int? ?? 0),
                              icon: const Icon(Icons.favorite),
                              label: const Text('Aceptar Invitación'),
                            )
                      ],
                    ),
                  );
                }
              }

              return SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 32.0),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          avatar(currentUser),
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 16.0),
                            child: Icon(Icons.favorite, color: Colors.pink, size: 60),
                          ),
                          avatar(partner),
                        ],
                      ),
                      const SizedBox(height: 30),
                      const Text('¡Tu relación está vinculada!', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 10),
                      Text('Pareja: $partnerName', style: const TextStyle(fontSize: 18, color: Colors.grey)),
                      const SizedBox(height: 40),
                      _isLoading 
                          ? const CircularProgressIndicator()
                          : ElevatedButton(
                              style: ElevatedButton.styleFrom(backgroundColor: Colors.red.shade100, foregroundColor: Colors.red.shade900),
                              onPressed: () => _breakUp(rel['id'] as int? ?? 0),
                              child: const Text('Quebrar 💔'),
                            ),
                      const SizedBox(height: 40),
                      const Divider(indent: 32, endIndent: 32),
                      const SizedBox(height: 20),
                      Center(
                        child: SegmentedButton<int>(
                          segments: const [
                            ButtonSegment(value: 0, label: Text('Galería'), icon: Icon(Icons.photo_library)),
                            ButtonSegment(value: 1, label: Text('Lugares'), icon: Icon(Icons.place)),
                          ],
                          selected: {_selectedIndex},
                          onSelectionChanged: (Set<int> newSelection) {
                            setState(() {
                              _selectedIndex = newSelection.first;
                            });
                          },
                        ),
                      ),
                      const SizedBox(height: 20),
                      _selectedIndex == 0
                          ? RelationshipGallery(
                              relationshipId: rel['id'] as int? ?? 0,
                              currentUserId: myUserId,
                            )
                          : SavedPlacesWidget(
                              relationshipId: rel['id'] as int? ?? 0,
                              currentUserId: myUserId,
                            ),
                    ],
                  ),
                ),
              );
            },
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, st) => Center(child: Text('Error: $e')),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, st) => Center(child: Text('Error: $e')),
      ),
    );
  }
}
