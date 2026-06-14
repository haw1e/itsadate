# 💖 ItsADate!

**ItsADate!** es una aplicación móvil diseñada exclusivamente para parejas. Su objetivo es mantener viva la chispa permitiendo a los usuarios compartir un espacio virtual privado para planificar citas inolvidables y dejarse mensajes de cariño a diario.

---

## ✨ Características Principales

*   💌 **Mensajitos Diarios:** Deja notas rápidas a tu pareja (ej. "¡Que tengas un lindo día! ❤️"). Los mensajes tienen un estilo de "estado" y desaparecen automáticamente a las 24 horas.
*   📅 **Planificador de Citas:** Organiza salidas especificando fecha, hora y el nombre del plan.
*   🗺️ **Mapas e integraciones:** 
    *   Buscador de direcciones autocompletado impulsado por **Photon (OpenStreetMap)**.
    *   Visualización interactiva del mapa al crear la cita usando `flutter_map`.
*   🔗 **Vínculo de Pareja:** Sistema de invitaciones donde dos usuarios unifican sus cuentas para compartir el mismo tablero de citas y mensajes.
*   🔔 **Notificaciones Push:** Recordatorios automatizados 2 días antes de la cita (gestionados por Supabase Edge Functions + Cron).
*   🛡️ **Panel de Administración:** Vista exclusiva para usuarios con rol de Admin para gestionar cuentas registradas en la plataforma.

---

## 🛠️ Tecnologías y Arquitectura

El proyecto está construido con un enfoque moderno y escalable:

### Frontend (Mobile App)
*   **Framework:** Flutter
*   **Gestor de Estado:** Riverpod (`flutter_riverpod`)
*   **Enrutamiento:** GoRouter
*   **Mapas y Geolocalización:** `flutter_map`, `latlong2`, `geolocator`.

### Backend (BaaS)
*   **Plataforma:** Supabase
*   **Autenticación:** Supabase Auth
*   **Base de Datos:** PostgreSQL (con Row Level Security para proteger la privacidad de cada pareja).
*   **Automatización:** `pg_cron` y `pg_net` para disparar webhooks.

---

## 🚀 Instalación y Ejecución Local

Sigue estos pasos para compilar la aplicación en tu entorno local:

### 1. Clonar el Repositorio
```bash
git clone https://github.com/TuUsuario/aplicacion-citas.git
cd aplicacion-citas/frontend_app
```

### 2. Variables de Entorno
Por seguridad, las claves de Supabase no están incluidas en el repositorio. Debes crear un archivo `.env` en la raíz de la carpeta `frontend_app` con el siguiente formato:

```env
SUPABASE_URL=https://tu_id_de_proyecto.supabase.co
SUPABASE_ANON_KEY=tu_clave_anon_secreta
```

### 3. Descargar Dependencias
```bash
flutter pub get
```

### 4. Ejecutar la App
Puedes correrla en un emulador o dispositivo físico conectado:
```bash
flutter run
```

### 5. Compilar APK (Release)
```bash
flutter build apk --release
```
El archivo generado se ubicará en: `build/app/outputs/flutter-apk/app-release.apk`

**Desarrollado con ❤️ usando Flutter.**
