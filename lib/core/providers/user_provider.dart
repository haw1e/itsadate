import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'supabase_provider.dart';

final customUserProvider = FutureProvider<Map<String, dynamic>?>((ref) async {
  final supabase = ref.watch(supabaseClientProvider);
  ref.watch(authStateProvider); // To refresh on auth changes
  final session = supabase.auth.currentSession;
  
  if (session == null) return null;
  
  final email = session.user.email;
  if (email == null) return null;

  try {
    final response = await supabase
        .from('users')
        .select()
        .eq('email', email)
        .maybeSingle();
        
    return response;
  } catch (e) {
    return null;
  }
});

final relationshipProvider = FutureProvider<Map<String, dynamic>?>((ref) async {
  final supabase = ref.watch(supabaseClientProvider);
  final customUser = await ref.watch(customUserProvider.future);
  
  if (customUser == null) return null;
  final userId = customUser['id'];

  try {
    // Buscar si hay una relación donde el usuario es user1 o user2
    final response = await supabase
        .from('relationships')
        .select('*, user1:users!user1_id(*), user2:users!user2_id(*)')
        .or('user1_id.eq.$userId,user2_id.eq.$userId')
        .maybeSingle();
        
    return response;
  } catch (e) {
    return null;
  }
});
