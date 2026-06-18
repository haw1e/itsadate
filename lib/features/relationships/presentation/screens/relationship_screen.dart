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
                      const SizedBox(height: 20),
                      _buildDurationSection(rel),
                      const SizedBox(height: 20),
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
                      const SizedBox(height: 60),
                      const Divider(indent: 64, endIndent: 64, thickness: 1, color: Colors.grey),
                      const SizedBox(height: 20),
                      _isLoading 
                          ? const SizedBox.shrink()
                          : TextButton(
                              style: TextButton.styleFrom(foregroundColor: Colors.red.shade200),
                              onPressed: () => _showBreakUpDialog(rel['id'] as int? ?? 0),
                              child: const Text('Quebrar relación 💔', style: TextStyle(fontSize: 13)),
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

  Widget _buildDurationSection(Map<String, dynamic> rel) {
    final startDateStr = rel['start_date'] as String?;
    if (startDateStr == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8.0),
        child: ElevatedButton.icon(
          onPressed: () => _selectStartDate(rel['id']),
          icon: const Icon(Icons.favorite, size: 20),
          label: const Text('Configurar fecha de inicio ❤️'),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.pink.shade50,
            foregroundColor: Colors.pink,
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          ),
        ),
      );
    }

    final startDate = DateTime.parse(startDateStr);
    final now = DateTime.now();
    final duration = _calculateDetailedDuration(startDate, now);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 12.0),
      child: InkWell(
        onTap: () => _showEditDeleteOptions(rel['id'], startDate),
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Colors.pink.shade50, Colors.white],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.pink.withOpacity(0.05),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
            border: Border.all(color: Colors.pink.shade100, width: 1),
          ),
          child: Column(
            children: [
              const Icon(Icons.favorite, color: Colors.pink, size: 28),
              const SizedBox(height: 12),
              Text(
                'Llevamos juntos',
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.pink.shade300,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                duration,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.pink,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.touch_app, size: 14, color: Colors.pink.shade200),
                  const SizedBox(width: 4),
                  Text(
                    'Presiona para editar',
                    style: TextStyle(fontSize: 11, color: Colors.pink.shade200),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showEditDeleteOptions(int relId, DateTime currentDate) async {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
      ),
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 12),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 20),
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: Colors.blue.shade100,
                  child: const Icon(Icons.edit, color: Colors.blue),
                ),
                title: const Text('Editar fecha de inicio'),
                onTap: () {
                  Navigator.pop(context);
                  _selectStartDate(relId, initialDate: currentDate);
                },
              ),
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: Colors.red.shade100,
                  child: const Icon(Icons.delete_outline, color: Colors.red),
                ),
                title: const Text('Eliminar contador'),
                onTap: () {
                  Navigator.pop(context);
                  _deleteStartDate(relId);
                },
              ),
              const SizedBox(height: 20),
            ],
          ),
        );
      },
    );
  }

  String _calculateDetailedDuration(DateTime start, DateTime end) {
    int years = end.year - start.year;
    int months = end.month - start.month;
    int days = end.day - start.day;

    if (days < 0) {
      final prevMonth = DateTime(end.year, end.month, 0);
      days += prevMonth.day;
      months--;
    }

    if (months < 0) {
      months += 12;
      years--;
    }

    List<String> parts = [];
    if (years > 0) parts.add('$years ${years == 1 ? 'año' : 'años'}');
    if (months > 0) parts.add('$months ${months == 1 ? 'mes' : 'meses'}');
    if (days > 0) parts.add('$days ${days == 1 ? 'día' : 'días'}');

    if (parts.isEmpty) return '0 días';
    
    if (parts.length == 1) return parts[0];
    if (parts.length == 2) return '${parts[0]} y ${parts[1]}';
    return '${parts[0]}, ${parts[1]} y ${parts[2]}';
  }

  Future<void> _selectStartDate(int relId, {DateTime? initialDate}) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initialDate ?? DateTime.now(),
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
      locale: const Locale('es', 'ES'),
    );

    if (picked != null) {
      setState(() => _isLoading = true);
      final supabase = ref.read(supabaseClientProvider);
      try {
        await supabase
            .from('relationships')
            .update({'start_date': picked.toIso8601String().split('T')[0]})
            .eq('id', relId);
        ref.invalidate(relationshipProvider);
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
      } finally {
        if (mounted) setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _deleteStartDate(int relId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar fecha'),
        content: const Text('¿Estás seguro de que quieres eliminar la fecha de inicio?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Eliminar')),
        ],
      ),
    );

    if (confirm == true) {
      setState(() => _isLoading = true);
      final supabase = ref.read(supabaseClientProvider);
      try {
        await supabase
            .from('relationships')
            .update({'start_date': null})
            .eq('id', relId);
        ref.invalidate(relationshipProvider);
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
      } finally {
        if (mounted) setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _showBreakUpDialog(int relId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Quebrar relación 💔'),
        content: const Text('¿Estás seguro de que quieres terminar la relación? Esta acción no se puede deshacer.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          TextButton(
            onPressed: () => Navigator.pop(context, true), 
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Quebrar'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      _breakUp(relId);
    }
  }
}
