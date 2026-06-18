# 💖 ItsADate!

**ItsADate!** es una aplicación móvil diseñada exclusivamente para parejas. Su objetivo es mantener viva la chispa permitiendo a los usuarios compartir un espacio virtual privado para planificar citas inolvidables, recordar momentos especiales y dejarse mensajes de cariño a diario.

---

## ✨ Características Principales

*   💌 **Mensajitos Diarios:** Deja notas rápidas a tu pareja (ej. "¡Que tengas un lindo día! ❤️"). Los mensajes tienen un estilo de "estado" y desaparecen automáticamente a las 24 horas.
*   🎡 **Ruleta de Citas:** ¿No saben qué hacer? Dejen que la suerte decida con una ruleta interactiva de ideas para citas.
*   📅 **Planificador de Citas:** Organiza salidas especificando fecha, hora y el nombre del plan.
*   🗺️ **Mapas e Integraciones:** 
    *   Buscador de direcciones autocompletado impulsado por **Photon (OpenStreetMap)**.
    *   Visualización interactiva del mapa al crear la cita usando `flutter_map`.
*   ⏳ **Contador de Relación:** Visualiza exactamente cuánto tiempo llevas con tu pareja en años, meses y días a través de una tarjeta interactiva y elegante.
*   🔗 **Vínculo de Pareja:** Sistema de invitaciones donde dos usuarios unifican sus cuentas para compartir el mismo tablero de citas, mensajes y galería.
*   🚀 **Actualizaciones OTA (Over-The-Air):** Sistema de actualizaciones automáticas integrado. La aplicación detecta nuevas versiones alojadas en Supabase y permite descargarlas e instalarlas directamente desde la app.
*   🛡️ **Seguridad y Privacidad:** 
    *   Protección contra "quiebres" accidentales: El botón de desvincular pareja está ubicado estratégicamente al final de la pantalla y requiere confirmación.
    *   Row Level Security (RLS) en base de datos para asegurar que solo tú y tu pareja vean su contenido.
*   🔔 **Notificaciones Push:** Recordatorios automatizados 2 días antes de la cita.

---

## 🛠️ Tecnologías y Arquitectura

El proyecto está construido con un enfoque moderno y escalable:

### Frontend (Mobile App)
*   **Framework:** Flutter
*   **Gestor de Estado:** Riverpod (`flutter_riverpod`)
*   **Enrutamiento:** GoRouter
*   **Localización:** `flutter_localizations` (Soporte completo para fechas y selectores en español).
*   **Mapas y Geolocalización:** `flutter_map`, `latlong2`, `geolocator`.
*   **Actualizaciones:** `ota_update`, `package_info_plus`.

### Backend (BaaS)
*   **Plataforma:** Supabase
*   **Autenticación:** Supabase Auth
*   **Base de Datos:** PostgreSQL
*   **Almacenamiento:** Supabase Storage (Buckets públicos para gestión de APKs y actualizaciones).

---

## 🚀 Instalación y Ejecución Local

Sigue estos pasos para compilar la aplicación en tu entorno local:

### 1. Clonar el Repositorio
```bash
git clone https://github.com/TuUsuario/itsadate.git
cd itsadate
```

### 2. Variables de Entorno
Crea un archivo `.env` en la raíz de la carpeta con el siguiente formato:

```env
SUPABASE_URL=https://tu_id_de_proyecto.supabase.co
SUPABASE_ANON_KEY=tu_clave_anon_secreta
```

### 3. Descargar Dependencias
```bash
flutter pub get
```

### 4. Compilar APK (Release)
Para generar la versión final optimizada para la mayoría de dispositivos:
```bash
flutter build apk --release --split-per-abi
```
El archivo recomendado se ubicará en: `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`

---

## 📲 Gestión de Actualizaciones (OTA)

Para distribuir nuevas versiones sin tiendas oficiales:
1. Sube el APK generado a tu bucket `app_updates` en Supabase.
2. Actualiza el archivo `current_version.json` en el mismo bucket con el nuevo `buildNumber` y la `url` pública del APK.
3. La aplicación detectará automáticamente el cambio al iniciarse.

**Desarrollado con ❤️ usando Flutter.**
