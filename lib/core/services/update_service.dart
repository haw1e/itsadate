import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:ota_update/ota_update.dart';

class UpdateService {
  // Cambiamos el nombre del archivo para forzar una nueva ruta en el servidor
  static const String _versionUrl = 'https://ynqgntatgwwntaosckob.supabase.co/storage/v1/object/public/app_updates/current_version.json';

  static Future<void> checkUpdate(BuildContext context) async {
    try {
      // Mensaje de diagnóstico
      // ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Buscando actualizaciones...'), duration: Duration(seconds: 1)));

      final String timestampUrl = '$_versionUrl?t=${DateTime.now().millisecondsSinceEpoch}';
      final response = await http.get(Uri.parse(timestampUrl));
      
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final String newVersion = data['version'] ?? '0.0.0';
        final dynamic newBuildNumber = data['buildNumber'];
        final String apkUrl = data['url'] ?? '';

        final packageInfo = await PackageInfo.fromPlatform();
        final int currentBuildNumber = int.tryParse(packageInfo.buildNumber.trim()) ?? 0;
        final int targetBuildNumber = newBuildNumber is int ? newBuildNumber : (int.tryParse(newBuildNumber.toString()) ?? 0);

        debugPrint('OTA: Actual $currentBuildNumber, Nueva $targetBuildNumber');

        if (targetBuildNumber > currentBuildNumber) {
          if (context.mounted) {
            _showUpdateDialog(context, newVersion, apkUrl);
          }
        } else {
          // Si quieres confirmar que funciona, descomenta esto para ver que leyó bien:
          // if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('App al día: v$currentBuildNumber (Internet: $targetBuildNumber)')));
        }
      } else {
        if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error Supabase: ${response.statusCode}'), backgroundColor: Colors.red));
      }
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error red: $e'), backgroundColor: Colors.red));
    }
  }

  static void _showUpdateDialog(BuildContext context, String version, String url) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('¡Nueva actualización! 🚀'),
        content: Text('Hay una nueva versión disponible (v$version). ¿Quieres actualizar ahora?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Más tarde'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _performUpdate(context, url);
            },
            child: const Text('Actualizar ahora'),
          ),
        ],
      ),
    );
  }

  static void _performUpdate(BuildContext context, String url) {
    try {
      OtaUpdate().execute(url, destinationFilename: 'itsadate_update.apk').listen(
        (OtaEvent event) {
          if (event.status == OtaStatus.DOWNLOADING) {
            debugPrint('Descargando: ${event.value}%');
            // Aquí se podría mostrar un SnackBar con el progreso si se desea
          } else if (event.status == OtaStatus.INSTALLING) {
            debugPrint('Instalando...');
          }
        },
        onError: (e) {
          debugPrint('Error en la actualización: $e');
        },
      );
    } catch (e) {
      debugPrint('No se pudo ejecutar la actualización: $e');
    }
  }
}