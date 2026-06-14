import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../../../core/providers/supabase_provider.dart';

class AppointmentDetailScreen extends ConsumerStatefulWidget {
  final Map<String, dynamic> appointment;
  const AppointmentDetailScreen({super.key, required this.appointment});

  @override
  ConsumerState<AppointmentDetailScreen> createState() => _AppointmentDetailScreenState();
}

class _AppointmentDetailScreenState extends ConsumerState<AppointmentDetailScreen> {
  late TextEditingController _nameController;
  late TextEditingController _addressController;
  final MapController _mapController = MapController();
  late DateTime _selectedDate;
  late TimeOfDay _selectedTime;
  late LatLng _selectedLocation;
  bool _isEditing = false;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.appointment['name']);
    _addressController = TextEditingController(text: widget.appointment['location_address']);
    final dt = DateTime.parse(widget.appointment['scheduled_datetime']);
    _selectedDate = dt;
    _selectedTime = TimeOfDay.fromDateTime(dt);
    
    final lat = widget.appointment['location_lat'] as num?;
    final lng = widget.appointment['location_lng'] as num?;
    _selectedLocation = (lat != null && lng != null) ? LatLng(lat.toDouble(), lng.toDouble()) : const LatLng(0, 0);
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime.now(),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime,
    );
    if (picked != null) {
      setState(() => _selectedTime = picked);
    }
  }

  Future<void> _openMap() async {
    final address = Uri.encodeComponent(_addressController.text);
    final url = Uri.parse('https://www.google.com/maps/search/?api=1&query=$address');
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } else {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No se pudo abrir el mapa')));
    }
  }

  Future<void> _saveChanges() async {
    setState(() => _isLoading = true);
    final supabase = ref.read(supabaseClientProvider);

    final newDateTime = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
      _selectedTime.hour,
      _selectedTime.minute,
    );

    try {
      await supabase.from('dates').update({
        'name': _nameController.text.trim(),
        'location_address': _addressController.text.trim(),
        'location_lat': _selectedLocation.latitude,
        'location_lng': _selectedLocation.longitude,
        'scheduled_datetime': newDateTime.toIso8601String(),
      }).eq('id', widget.appointment['id']);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Cita actualizada')));
        setState(() => _isEditing = false);
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _deleteAppointment() async {
    setState(() => _isLoading = true);
    final supabase = ref.read(supabaseClientProvider);
    try {
      await supabase.from('dates').delete().eq('id', widget.appointment['id']);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Cita eliminada')));
        context.pop();
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _searchAddress() async {
    final query = _addressController.text;
    if (query.isEmpty) return;

    setState(() => _isLoading = true);

    try {
      final url = Uri.parse('https://nominatim.openstreetmap.org/search?q=${Uri.encodeComponent(query)}&format=json&addressdetails=1&limit=5');
      final response = await http.get(url, headers: {'User-Agent': 'aplicacion_citas'});
      
      if (response.statusCode == 200) {
        final List results = json.decode(response.body);
        if (results.isEmpty) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No se encontraron resultados')));
          return;
        }
        
        if (mounted) {
          showModalBottomSheet(
            context: context,
            builder: (context) {
              return ListView.builder(
                itemCount: results.length,
                itemBuilder: (context, index) {
                  final place = results[index];
                  return ListTile(
                    leading: const Icon(Icons.location_on),
                    title: Text(place['display_name'] ?? 'Ubicación desconocida'),
                    onTap: () {
                      Navigator.pop(context);
                      final lat = double.parse(place['lat']);
                      final lon = double.parse(place['lon']);
                      final newLatLng = LatLng(lat, lon);
                      setState(() {
                        _addressController.text = place['display_name'];
                        _selectedLocation = newLatLng;
                      });
                      _mapController.move(newLatLng, 14.0);
                    },
                  );
                },
              );
            }
          );
        }
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Error al buscar dirección')));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _getAddressFromLatLng(LatLng point) async {
    try {
      final url = Uri.parse('https://nominatim.openstreetmap.org/reverse?lat=${point.latitude}&lon=${point.longitude}&format=json');
      final response = await http.get(url, headers: {'User-Agent': 'aplicacion_citas'});
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['display_name'] != null) {
          setState(() {
            _addressController.text = data['display_name'];
          });
        }
      }
    } catch (e) {
      // Ignore
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Detalles de la Cita'),
        actions: [
          IconButton(
            icon: Icon(_isEditing ? Icons.close : Icons.edit),
            onPressed: () {
              setState(() {
                _isEditing = !_isEditing;
                if (!_isEditing) {
                  // Reset changes if cancelled
                  _nameController.text = widget.appointment['name'];
                  _addressController.text = widget.appointment['location_address'];
                  final dt = DateTime.parse(widget.appointment['scheduled_datetime']);
                  _selectedDate = dt;
                  _selectedTime = TimeOfDay.fromDateTime(dt);
                  final lat = widget.appointment['location_lat'] as num?;
                  final lng = widget.appointment['location_lng'] as num?;
                  _selectedLocation = (lat != null && lng != null) ? LatLng(lat.toDouble(), lng.toDouble()) : const LatLng(0, 0);
                }
              });
            },
          )
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(Icons.favorite, size: 80, color: Colors.pink),
            const SizedBox(height: 20),
            
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(labelText: 'Nombre de la cita'),
              enabled: _isEditing,
            ),
            const SizedBox(height: 16),
            
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _addressController,
                    decoration: const InputDecoration(labelText: 'Dirección'),
                    enabled: _isEditing,
                    onSubmitted: _isEditing ? (_) => _searchAddress() : null,
                  ),
                ),
                if (_isEditing)
                  IconButton(
                    icon: const Icon(Icons.search),
                    onPressed: _searchAddress,
                  )
              ],
            ),
            const SizedBox(height: 16),
            
            Container(
              height: 250,
              decoration: BoxDecoration(border: Border.all(color: Colors.grey)),
              child: FlutterMap(
                mapController: _mapController,
                options: MapOptions(
                  initialCenter: _selectedLocation.latitude == 0 && _selectedLocation.longitude == 0 ? const LatLng(40.4168, -3.7038) : _selectedLocation,
                  initialZoom: 14,
                  onTap: _isEditing ? (tapPosition, point) {
                    setState(() => _selectedLocation = point);
                    _getAddressFromLatLng(point);
                  } : null,
                ),
                children: [
                  TileLayer(
                    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.example.aplicacion_citas',
                  ),
                  if (_selectedLocation.latitude != 0 || _selectedLocation.longitude != 0)
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: _selectedLocation,
                          width: 80,
                          height: 80,
                          child: const Icon(Icons.location_on, color: Colors.red, size: 40),
                        ),
                      ],
                    ),
                ],
              ),
            ),
            if (_isEditing)
              const Padding(
                padding: EdgeInsets.only(top: 8.0),
                child: Text('Toca el mapa para cambiar la ubicación', style: TextStyle(fontSize: 12, color: Colors.grey), textAlign: TextAlign.center),
              ),

            const SizedBox(height: 16),
            
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isEditing ? _pickDate : null,
                    icon: const Icon(Icons.calendar_today),
                    label: Text(DateFormat('dd/MM/yyyy').format(_selectedDate)),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isEditing ? _pickTime : null,
                    icon: const Icon(Icons.access_time),
                    label: Text(_selectedTime.format(context)),
                  ),
                ),
              ],
            ),
            
            const SizedBox(height: 32),
            
            if (_isEditing)
              _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : ElevatedButton.icon(
                      onPressed: _saveChanges,
                      icon: const Icon(Icons.save),
                      label: const Text('Guardar Cambios'),
                    )
            else
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ElevatedButton.icon(
                    onPressed: _openMap,
                    icon: const Icon(Icons.map),
                    label: const Text('Abrir en App de Mapas'),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.red.shade100, foregroundColor: Colors.red.shade900),
                    onPressed: _deleteAppointment,
                    icon: const Icon(Icons.delete),
                    label: const Text('Eliminar Cita'),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
