import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../core/providers/supabase_provider.dart';
import '../../../../core/providers/user_provider.dart';
import '../../../../notification_service.dart';
import '../../../../core/services/update_service.dart';
import '../../../wheel/presentation/widgets/wheel_access_button.dart';


final refreshDatesProvider = StateProvider<int>((ref) => 0);

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  @override
  void initState() {
    super.initState();
    // Usamos Future.microtask para asegurarnos de que el widget está construido
    // y Riverpod está listo antes de leer el provider.
    Future.microtask(() {
      // Llama al servicio para que pida permisos y guarde el token
      ref.read(notificationServiceProvider).initNotifications();
      // Revisar actualizaciones OTA
      UpdateService.checkUpdate(context);
    });
  }

  @override
  Widget build(BuildContext context) {
    final supabase = ref.watch(supabaseClientProvider);
    final customUserAsync = ref.watch(customUserProvider);
    final relAsync = ref.watch(relationshipProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tus Citas'),
        actions: [
          customUserAsync.when(
            data: (user) {
              if (user != null && user['role_id'] == 1) { // 1 es Admin
                return IconButton(
                  icon: const Icon(Icons.admin_panel_settings),
                  onPressed: () => context.push('/admin'),
                );
              }
              return const SizedBox.shrink();
            },
            loading: () => const SizedBox.shrink(),
            error: (_, __) => const SizedBox.shrink(),
          ),
          relAsync.when(
            data: (rel) {
              if (rel != null && rel['status'] == 'accepted') {
                final user1 = rel['user1'];
                final user2 = rel['user2'];
                
                Widget avatar(Map<String, dynamic>? usr) {
                  final url = usr?['avatar_url'] as String?;
                  if (url != null && url.startsWith('data:image')) {
                    return CircleAvatar(
                      radius: 14,
                      backgroundImage: MemoryImage(base64Decode(url.split(',').last)),
                    );
                  }
                  return const CircleAvatar(
                    radius: 14,
                    backgroundColor: Colors.pink,
                    child: Icon(Icons.person, size: 16, color: Colors.white),
                  );
                }

                return GestureDetector(
                  onTap: () => context.push('/relationship'),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8.0),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        avatar(user1),
                        const Icon(Icons.favorite, color: Colors.pink, size: 16),
                        avatar(user2),
                      ],
                    ),
                  ),
                );
              }
              return IconButton(
                icon: const Icon(Icons.favorite),
                onPressed: () => context.push('/relationship'),
              );
            },
            loading: () => const SizedBox.shrink(),
            error: (_, __) => const SizedBox.shrink(),
          ),
          IconButton(
            icon: const Icon(Icons.account_circle),
            onPressed: () => context.push('/profile'),
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              final confirm = await showDialog<bool>(
                context: context,
                builder: (context) => AlertDialog(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  title: const Column(
                    children: [
                      Icon(Icons.exit_to_app, color: Colors.pink, size: 50),
                      SizedBox(height: 10),
                      Text('¿Cerrar Sesión?', textAlign: TextAlign.center),
                    ],
                  ),
                  content: const Text('¿Estás seguro de que quieres salir de tu cuenta?', textAlign: TextAlign.center),
                  actionsAlignment: MainAxisAlignment.spaceEvenly,
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar', style: TextStyle(color: Colors.grey))),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.pink, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))), 
                      onPressed: () => Navigator.pop(context, true), 
                      child: const Text('Sí, salir')
                    ),
                  ],
                ),
              );
              if (confirm == true) {
                await supabase.auth.signOut();
                if (context.mounted) {
                  context.go('/login');
                }
              }
            },
          )
        ],
      ),
      body: customUserAsync.when(
        data: (user) {
          if (user == null) return const Center(child: Text('Cargando perfil...'));

          return relAsync.when(
            data: (rel) {
              if (rel == null || rel['status'] != 'accepted') {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text('Debes vincularte con tu pareja para ver y crear citas.'),
                      const SizedBox(height: 20),
                      ElevatedButton(
                        onPressed: () => context.push('/relationship'),
                        child: const Text('Configurar Relación'),
                      )
                    ],
                  ),
                );
              }

              // Tiene relación aceptada, cargar mensajes y citas
              return RefreshIndicator(
                onRefresh: () async {
                  ref.read(refreshDatesProvider.notifier).state++;
                  await Future.delayed(const Duration(milliseconds: 500));
                },
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(
                      child: _DailyMessagesSection(
                        relationshipId: rel['id'], 
                        currentUserId: user['id'],
                        user1: rel['user1'],
                        user2: rel['user2'],
                      ),
                    ),
                    const SliverToBoxAdapter(child: WheelAccessButton()),
                    const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                        child: Text('Próximas Citas 📅', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.pink)),
                      ),
                    ),
                    _DatesListSliver(relationshipId: rel['id']),
                  ],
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
      floatingActionButton: relAsync.maybeWhen(
        data: (rel) {
          if (rel != null && rel['status'] == 'accepted') {
            return FloatingActionButton.extended(
              onPressed: () async {
                final result = await context.push('/new-appointment');
                if (result == true) ref.read(refreshDatesProvider.notifier).state++;
              },
              label: const Text('Nueva Cita'),
              icon: const Icon(Icons.add),
              backgroundColor: Colors.pink,
            );
          }
          return null;
        },
        orElse: () => null,
      ),
    );
  }
}

class _DailyMessagesSection extends ConsumerWidget {
  final int relationshipId;
  final int currentUserId;
  final Map<String, dynamic> user1;
  final Map<String, dynamic> user2;
  const _DailyMessagesSection({
    required this.relationshipId, 
    required this.currentUserId,
    required this.user1,
    required this.user2,
  });

  void _showMessageDialog(BuildContext context, dynamic supabase, Map<String, dynamic>? existingMessage, WidgetRef ref) {
    final controller = TextEditingController(text: existingMessage?['message']);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(existingMessage == null ? 'Nuevo Mensajito 💌' : 'Editar Mensaje'),
        content: TextField(
          controller: controller,
          maxLength: 150,
          decoration: const InputDecoration(hintText: 'Ej: Te amo mucho ❤️', border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          ElevatedButton(
            onPressed: () async {
              if (controller.text.trim().isEmpty) return;
              try {
                if (existingMessage == null) {
                  await supabase.from('daily_messages').insert({
                    'relationship_id': relationshipId,
                    'user_id': currentUserId,
                    'message': controller.text.trim(),
                  });
                } else {
                  await supabase.from('daily_messages').update({
                    'message': controller.text.trim(),
                  }).eq('id', existingMessage['id']);
                }
                if (context.mounted) {
                  ref.read(refreshDatesProvider.notifier).state++; // Forzar recarga
                  Navigator.pop(context);
                }
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se pudo guardar: $e')));
                }
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.pink, foregroundColor: Colors.white),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final supabase = ref.watch(supabaseClientProvider);
    final refreshKey = ref.watch(refreshDatesProvider);

    return StreamBuilder<List<Map<String, dynamic>>>(
      key: ValueKey('msgs_$refreshKey'),
      stream: supabase
          .from('daily_messages')
          .stream(primaryKey: ['id'])
          .eq('relationship_id', relationshipId)
          .order('created_at', ascending: false),
      builder: (context, snapshot) {
        final now = DateTime.now();
        
        // Filtrar mensajes que tengan menos de 24 horas de antigüedad
        final messages = (snapshot.data ?? []).where((m) {
          final createdAt = DateTime.parse(m['created_at']);
          return now.difference(createdAt).inHours < 24;
        }).toList();

        final myMessage = messages.where((m) => m['user_id'] == currentUserId).firstOrNull;
        final partnerMessages = messages.where((m) => m['user_id'] != currentUserId).toList();

        return Padding(
          padding: const EdgeInsets.all(12.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Mensajes Diarios 💌', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.pink)),
              const SizedBox(height: 10),
              if (partnerMessages.isEmpty && myMessage == null)
                 const Padding(
                   padding: EdgeInsets.only(bottom: 10.0),
                   child: Text('No hay mensajes hoy. ¡Anímate a dejar uno!', style: TextStyle(color: Colors.grey)),
                 ),
              
              ...partnerMessages.map((m) {
                final mUser = m['user_id'] == user1['id'] ? user1 : user2;
                return _MessageCard(
                  message: m,
                  isMine: false,
                  messageUser: mUser,
                  onEdit: () {},
                  onDelete: () {},
                );
              }),
              
              if (myMessage != null)
                _MessageCard(
                  message: myMessage,
                  isMine: true,
                  messageUser: myMessage['user_id'] == user1['id'] ? user1 : user2,
                  onEdit: () => _showMessageDialog(context, supabase, myMessage, ref),
                  onDelete: () async {
                    await supabase.from('daily_messages').delete().eq('id', myMessage['id']);
                    ref.read(refreshDatesProvider.notifier).state++; // Forzar recarga
                  },
                )
              else
                ElevatedButton.icon(
                  onPressed: () => _showMessageDialog(context, supabase, null, ref),
                  icon: const Icon(Icons.edit),
                  label: const Text('Dejar un mensajito'),
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.pink.shade50, foregroundColor: Colors.pink, elevation: 0),
                ),
            ],
          ),
        );
      }
    );
  }
}

class _MessageCard extends StatelessWidget {
  final Map<String, dynamic> message;
  final bool isMine;
  final Map<String, dynamic> messageUser;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _MessageCard({
    required this.message, 
    required this.isMine, 
    required this.messageUser,
    required this.onEdit, 
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final avatarUrl = messageUser['avatar_url'] as String?;
    Widget leadingAvatar;
    
    if (avatarUrl != null && avatarUrl.startsWith('data:image')) {
      leadingAvatar = CircleAvatar(
        backgroundImage: MemoryImage(base64Decode(avatarUrl.split(',').last)),
      );
    } else {
      leadingAvatar = CircleAvatar(
        backgroundColor: isMine ? Colors.pink.shade200 : Colors.pink,
        child: const Icon(Icons.person, color: Colors.white),
      );
    }

    return Card(
      color: isMine ? Colors.pink.shade50 : Colors.white,
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15), side: BorderSide(color: isMine ? Colors.pink.shade200 : Colors.grey.shade200)),
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: leadingAvatar,
        title: Text(
          message['message'], 
          style: const TextStyle(fontSize: 16, color: Colors.black87, fontWeight: FontWeight.w600)
        ),
        subtitle: Text(
          isMine ? 'Tú' : (messageUser['name'] ?? 'Tu pareja'), 
          style: TextStyle(color: Colors.grey.shade700, fontSize: 13)
        ),
        trailing: isMine ? Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(icon: const Icon(Icons.edit, size: 20, color: Colors.blue), onPressed: onEdit),
            IconButton(icon: const Icon(Icons.delete, size: 20, color: Colors.red), onPressed: onDelete),
          ],
        ) : null,
      ),
    );
  }
}

class _DatesListSliver extends ConsumerWidget {
  final int relationshipId;
  const _DatesListSliver({required this.relationshipId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final supabase = ref.watch(supabaseClientProvider);
    final refreshKey = ref.watch(refreshDatesProvider);

    return StreamBuilder<List<Map<String, dynamic>>>(
      key: ValueKey(refreshKey),
      stream: supabase
          .from('dates')
          .stream(primaryKey: ['id'])
          .eq('relationship_id', relationshipId)
          .order('scheduled_datetime', ascending: true),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SliverToBoxAdapter(child: Center(child: CircularProgressIndicator()));
        }
        if (snapshot.hasError) {
          return SliverToBoxAdapter(child: Center(child: Text('Error: ${snapshot.error}')));
        }

        final dates = snapshot.data ?? [];

        if (dates.isEmpty) {
          return const SliverToBoxAdapter(
            child: SizedBox(
              height: 200,
              child: Center(child: Text('No tienes citas programadas aún.')),
            ),
          );
        }

        return SliverPadding(
          padding: const EdgeInsets.all(12),
          sliver: SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final date = dates[index];
                final dateTime = DateTime.parse(date['scheduled_datetime']);
                
                return Card(
                  elevation: 4,
                  margin: const EdgeInsets.symmetric(vertical: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(color: Colors.pink.shade100, width: 1.5),
                  ),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    leading: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.pink.shade50,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.favorite, color: Colors.pink),
                    ),
                    title: Text(
                      date['name'] ?? 'Cita',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                    ),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 8.0),
                      child: Text(
                        '${DateFormat('dd/MM/yyyy HH:mm').format(dateTime)}\n${date['location_address']}',
                        style: TextStyle(color: Colors.grey.shade700, height: 1.4),
                      ),
                    ),
                    isThreeLine: true,
                    onTap: () {
                      context.push('/appointment-detail', extra: date);
                    },
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline, color: Colors.red),
                      onPressed: () async {
                        final confirm = await showDialog<bool>(
                          context: context,
                          builder: (context) => AlertDialog(
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                            title: const Column(
                              children: [
                                Icon(Icons.heart_broken, color: Colors.red, size: 50),
                                SizedBox(height: 10),
                                Text('¿Cancelar cita?', textAlign: TextAlign.center),
                              ],
                            ),
                            content: const Text('¿Estás seguro de que quieres cancelar esta cita especial?', textAlign: TextAlign.center),
                            actionsAlignment: MainAxisAlignment.spaceEvenly,
                            actions: [
                              TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('No, mantener', style: TextStyle(color: Colors.grey))),
                              ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))), onPressed: () => Navigator.pop(context, true), child: const Text('Sí, cancelar')),
                            ],
                          ),
                        );
                        if (confirm == true) {
                          await supabase.from('dates').delete().eq('id', date['id']);
                          ref.read(refreshDatesProvider.notifier).state++;
                        }
                      },
                    ),
                  ),
                );
              },
              childCount: dates.length,
            ),
          ),
        );
      },
    );
  }
}
