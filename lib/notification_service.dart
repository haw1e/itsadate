import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'core/providers/supabase_provider.dart';
import 'core/router/app_router.dart';
import 'dart:convert';

// Provider para acceder fácilmente a nuestro servicio desde cualquier parte de la app
final notificationServiceProvider = Provider<NotificationService>((ref) {
  return NotificationService(ref);
});

class NotificationService {
  final Ref _ref;
  NotificationService(this._ref);

  final _firebaseMessaging = FirebaseMessaging.instance;
  final _localNotifications = FlutterLocalNotificationsPlugin();

  /// Inicializa toda la configuración de notificaciones.
  Future<void> initNotifications() async {
    // 1. Pedir permiso al usuario (necesario en iOS y Android 13+)
    await _firebaseMessaging.requestPermission();

    // Inicializar notificaciones locales
    const androidInitializationSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    // TODO: Añadir configuración para iOS si es necesario (DarwinInitializationSettings)
    const initializationSettings = InitializationSettings(
      android: androidInitializationSettings,
    );
    await _localNotifications.initialize(
      initializationSettings,
      // Se activa cuando se toca una notificación local (la que se muestra en primer plano)
      onDidReceiveNotificationResponse: (details) {
        final payload = details.payload;
        if (payload != null) _handleNavigation(jsonDecode(payload));
      },
    );

    // Configurar manejadores de notificaciones
    _handleForegroundMessages();
    await _setupInteractedMessage();

    // 2. Obtener el token FCM único de este dispositivo
    final fcmToken = await _firebaseMessaging.getToken();
    
    if (fcmToken == null) {
      print('Error: No se pudo obtener el token FCM.');
      return;
    }
    print('✅ FCM Token: $fcmToken'); // Útil para depurar

    // 3. Guardar el token en la base de datos de Supabase
    await _saveTokenToDatabase(fcmToken);

    // 4. Escuchar si el token cambia (raro, pero puede pasar) y guardarlo de nuevo
    _firebaseMessaging.onTokenRefresh.listen(_saveTokenToDatabase);
  }

  /// Guarda el token en la tabla 'users' del usuario actualmente logueado.
  Future<void> _saveTokenToDatabase(String token) async {
    try {
      final supabase = _ref.read(supabaseClientProvider);
      final userEmail = supabase.auth.currentUser?.email;

      if (userEmail == null) {
        print('Usuario no autenticado, no se puede guardar el token.');
        return;
      }

      // Usamos el email para encontrar al usuario en tu tabla 'users'
      // y actualizar su fcm_token.
      final response = await supabase
          .from('users')
          .update({'fcm_token': token})
          .eq('email', userEmail);

      // 'response' puede ser nulo si no se encuentra ninguna fila que coincida.
      // Esto es normal si el usuario acaba de registrarse y la función de trigger aún no se ha ejecutado.
      // No es un error crítico.
      
      print('✅ Token guardado/actualizado en Supabase para el usuario: $userEmail');

    } catch (e) {
      print('❌ Error guardando el token en Supabase: $e');
    }
  }

  /// Maneja los mensajes recibidos mientras la app está en primer plano.
  void _handleForegroundMessages() {
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      print('📱 Mensaje recibido en primer plano!');
      print('Título: ${message.notification?.title}');
      print('Cuerpo: ${message.notification?.body}');

      if (message.notification != null) {
        // Mostrar la notificación localmente
        _localNotifications.show(
          message.hashCode,
          message.notification!.title,
          message.notification!.body,
          const NotificationDetails(
            android: AndroidNotificationDetails(
              'high_importance_channel', // ID del canal
              'High Importance Notifications',
              importance: Importance.max,
            ),
          ),
          payload: jsonEncode(message.data), // Pasamos los datos para la navegación
        );
      }
    });
  }

  /// Configura el manejador para cuando se abre la app desde una notificación
  /// (ya sea desde estado terminado o en segundo plano).
  Future<void> _setupInteractedMessage() async {
    // Caso 1: La app estaba terminada y se abre por la notificación.
    RemoteMessage? initialMessage = await _firebaseMessaging.getInitialMessage();
    if (initialMessage != null && initialMessage.data.containsKey('screen')) {
      _handleNavigation(initialMessage.data);
    }

    // Caso 2: La app estaba en segundo plano y se abre por la notificación.
    FirebaseMessaging.onMessageOpenedApp.listen((message) {
      if (message.data.containsKey('screen')) _handleNavigation(message.data);
    });
  }

  /// Lógica unificada para navegar cuando se toca una notificación.
  void _handleNavigation(Map<String, dynamic> data) {
    final screen = data['screen'] as String?;
    if (screen == null) return;

    print('📲 Navegando a la pantalla: $screen');

    // Usamos el provider del router para navegar a la pantalla especificada.
    final router = _ref.read(appRouterProvider);
    router.push(screen);
  }
}