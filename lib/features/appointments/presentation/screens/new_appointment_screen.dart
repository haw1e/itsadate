import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:intl/intl.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'dart:convert';
import 'dart:async';
import 'package:http/http.dart' as http;
import '../../../../core/providers/supabase_provider.dart';
import '../../../../core/providers/user_provider.dart';

class NewAppointmentScreen extends ConsumerStatefulWidget {
  const NewAppointmentScreen({super.key});

  @override
  ConsumerState<NewAppointmentScreen> createState() => _NewAppointmentScreenState();
}

class _NewAppointmentScreenState extends ConsumerState<NewAppointmentScreen> {
  final _nameController = TextEditingController();
  final _addressController = TextEditingController();
  final _mapController = MapController();
  
  LatLng _mapCenter = const LatLng(0, 0); // Default, updated on init
  LatLng? _selectedLocation;
  DateTime? _selectedDate;
  TimeOfDay? _selectedTime;
  bool _isLoading = false;
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _nameController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _getUserLocation();
  }

  Future<void> _getUserLocation() async {
    bool serviceEnabled;
    LocationPermission permission;

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return;

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return;
    }
    
    if (permission == LocationPermission.deniedForever) return;

    final position = await Geolocator.getCurrentPosition();
    setState(() {
      _mapCenter = LatLng(position.latitude, position.longitude);
      _selectedLocation = _mapCenter;
    });
    
    _getAddressFromLatLng(_mapCenter);
    
    if (_mapController.camera.center != const LatLng(0,0)) {
       _mapController.move(_mapCenter, 15.0);
    }
  }

  Future<void> _searchAddress() async {
    final query = _addressController.text;
    if (query.isEmpty) return;

    try {
      List<Location> locations = await locationFromAddress(query);
      if (locations.isNotEmpty) {
        final loc = locations.first;
        final newLatLng = LatLng(loc.latitude, loc.longitude);
        setState(() {
          _mapCenter = newLatLng;
          _selectedLocation = newLatLng;
        });
        _mapController.move(newLatLng, 15.0);
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Dirección no encontrada')));
    }
  }

  Future<void> _getAddressFromLatLng(LatLng point) async {
    try {
      List<Placemark> placemarks = await placemarkFromCoordinates(point.latitude, point.longitude);
      if (placemarks.isNotEmpty) {
        final place = placemarks.first;
        setState(() {
          _addressController.text = '${place.street}, ${place.locality}, ${place.country}';
        });
      }
    } catch (e) {
      // Ignore
    }
  }

  Future<Iterable<Map<String, dynamic>>> _getSuggestions(String query) async {
    // Cancelamos el temporizador anterior si el usuario sigue escribiendo
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    
    Completer<Iterable<Map<String, dynamic>>> completer = Completer();
    
    // Esperamos 1000ms (1 segundo) sin teclear antes de ejecutar la petición HTTP
    _debounce = Timer(const Duration(milliseconds: 1000), () async {
      // Usamos la API de Photon, que SÍ permite autocompletado y es rapidísima.
      // Le agregamos " Chile" al final del texto para priorizar resultados chilenos.
      final encodedQuery = Uri.encodeComponent('$query Chile');
      final url = Uri.parse('https://photon.komoot.io/api/?q=$encodedQuery&limit=5');
      try {
        final response = await http.get(url, headers: {'User-Agent': 'aplicacion_citas'});
        if (response.statusCode == 200) {
          final data = json.decode(response.body);
          final features = data['features'] as List<dynamic>;
          
          final results = features.map((f) {
            final props = f['properties'];
            final coords = f['geometry']['coordinates']; // En GeoJSON viene como [lon, lat]
            
            final name = props['name'] ?? '';
            final city = props['city'] ?? props['state'] ?? '';
            final display = [name, city].where((e) => e.toString().isNotEmpty).join(', ');

            return {
              'display_name': display.isEmpty ? 'Ubicación desconocida' : display,
              'lat': coords[1].toString(), // Latitud
              'lon': coords[0].toString(), // Longitud
            };
          }).toList();
          
          completer.complete(results);
        } else {
          completer.complete(const Iterable<Map<String, dynamic>>.empty());
        }
      } catch (e) {
        completer.complete(const Iterable<Map<String, dynamic>>.empty());
      }
    });

    return completer.future;
  }

  void _selectDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now().add(const Duration(days: 1)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null && mounted) {
      setState(() => _selectedDate = picked);
    }
  }

  void _selectTime() async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );
    if (picked != null && mounted) {
      setState(() => _selectedTime = picked);
    }
  }

  Future<void> _saveAppointment() async {
    if (_nameController.text.isEmpty || _selectedLocation == null || _selectedDate == null || _selectedTime == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Por favor completa todos los campos')));
      return;
    }

    setState(() => _isLoading = true);

    try {
      final customUser = await ref.read(customUserProvider.future);
      final rel = await ref.read(relationshipProvider.future);
      
      if (customUser == null || rel == null) {
        throw Exception('No tienes una relación vinculada');
      }

      final scheduledDateTime = DateTime(
        _selectedDate!.year,
        _selectedDate!.month,
        _selectedDate!.day,
        _selectedTime!.hour,
        _selectedTime!.minute,
      );

      final supabase = ref.read(supabaseClientProvider);

      await supabase.from('dates').insert({
        'relationship_id': rel['id'],
        'name': _nameController.text.trim(),
        'location_address': _addressController.text.trim().isEmpty ? 'Ubicación seleccionada en mapa' : _addressController.text.trim(),
        'location_lat': _selectedLocation!.latitude,
        'location_lng': _selectedLocation!.longitude,
        'scheduled_datetime': scheduledDateTime.toIso8601String(),
        'created_by': customUser['id'],
      });

      if (mounted) {
        await showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.favorite, color: Colors.pink, size: 80),
                const SizedBox(height: 20),
                const Text(
                  '¡Es una cita!',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.pink),
                ),
                const SizedBox(height: 10),
                const Text('Tu cita se ha programado exitosamente y ya está en el calendario.', textAlign: TextAlign.center),
                const SizedBox(height: 20),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.pink, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)), minimumSize: const Size(double.infinity, 45)),
                  onPressed: () => Navigator.pop(context),
                  child: const Text('¡Genial!'),
                ),
              ],
            ),
          ),
        );
        if (mounted) context.pop(true);
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasDate = _selectedDate != null;
    final hasTime = _selectedTime != null;

    return Scaffold(
      appBar: AppBar(title: const Text('Programar Cita')),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Nombre de la cita',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              Autocomplete<Map<String, dynamic>>(
                optionsBuilder: (TextEditingValue textEditingValue) async {
                  if (textEditingValue.text.length < 3) {
                    return const Iterable<Map<String, dynamic>>.empty();
                  }
                  return await _getSuggestions(textEditingValue.text);
                },
                displayStringForOption: (Map<String, dynamic> option) => option['display_name'] as String,
                onSelected: (Map<String, dynamic> selection) {
                  final lat = double.parse(selection['lat']);
                  final lon = double.parse(selection['lon']);
                  final newLatLng = LatLng(lat, lon);
                  setState(() {
                    _mapCenter = newLatLng;
                    _selectedLocation = newLatLng;
                    _addressController.text = selection['display_name'];
                  });
                  _mapController.move(newLatLng, 15.0);
                },
                fieldViewBuilder: (context, controller, focusNode, onEditingComplete) {
                  return TextField(
                    controller: controller,
                    focusNode: focusNode,
                    decoration: InputDecoration(
                      labelText: 'Buscar dirección',
                      border: const OutlineInputBorder(),
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.search),
                        onPressed: () {
                          _addressController.text = controller.text;
                          _searchAddress();
                        },
                      ),
                    ),
                    onChanged: (value) => _addressController.text = value,
                    onSubmitted: (value) {
                      _addressController.text = value;
                      _searchAddress();
                    },
                  );
                },
              ),
              const SizedBox(height: 16),
              Container(
                height: 300,
                decoration: BoxDecoration(border: Border.all(color: Colors.grey)),
                child: FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: _mapCenter,
                    initialZoom: 13,
                    onTap: (tapPosition, point) {
                      setState(() => _selectedLocation = point);
                      _getAddressFromLatLng(point);
                    },
                  ),
                  children: [
                    TileLayer(
                      // Añadir {s} y subdominios permite al navegador descargar el mapa en paralelo
                      urlTemplate: 'https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png',
                      subdomains: const ['a', 'b', 'c'],
                      userAgentPackageName: 'com.example.aplicacion_citas',
                      keepBuffer: 3, // Mantiene partes del mapa en memoria para evitar parpadeos
                    ),
                    if (_selectedLocation != null)
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: _selectedLocation!,
                            width: 80,
                            height: 80,
                            child: const Icon(Icons.location_on, color: Colors.red, size: 40),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      icon: const Icon(Icons.calendar_today),
                      label: Text(hasDate ? DateFormat('dd/MM/yyyy').format(_selectedDate!) : 'Fecha'),
                      onPressed: _selectDate,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      icon: const Icon(Icons.access_time),
                      label: Text(hasTime ? _selectedTime!.format(context) : 'Hora'),
                      onPressed: _selectTime,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 40),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  OutlinedButton(
                    onPressed: () => context.pop(),
                    child: const Text('Volver'),
                  ),
                  _isLoading
                    ? const CircularProgressIndicator()
                    : ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: Colors.pink, foregroundColor: Colors.white),
                        onPressed: _saveAppointment,
                        child: const Text('¡Es una cita!'),
                      ),
                ],
              )
            ],
          ),
        ),
      ),
    );
  }
}