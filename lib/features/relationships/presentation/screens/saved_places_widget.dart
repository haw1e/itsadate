import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'dart:convert';
import 'dart:async';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/providers/supabase_provider.dart';

final refreshSavedPlacesProvider = StateProvider<int>((ref) => 0);

class SavedPlacesWidget extends ConsumerWidget {
  final int relationshipId;
  final int currentUserId;

  const SavedPlacesWidget({
    super.key,
    required this.relationshipId,
    required this.currentUserId,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final supabase = ref.watch(supabaseClientProvider);
    final refreshKey = ref.watch(refreshSavedPlacesProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Lugares por Visitar 🗺️', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.pink)),
              IconButton(
                icon: const Icon(Icons.add_location_alt, color: Colors.pink),
                onPressed: () async {
                  final result = await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => SavedPlaceFormScreen(
                        relationshipId: relationshipId,
                      ),
                    ),
                  );
                  if (result == true) {
                    ref.read(refreshSavedPlacesProvider.notifier).state++;
                  }
                },
              ),
            ],
          ),
        ),
        StreamBuilder<List<Map<String, dynamic>>>(
          key: ValueKey('places_$refreshKey'),
          stream: supabase.from('saved_places').stream(primaryKey: ['id']).eq('relationship_id', relationshipId).order('created_at', ascending: false),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
              return const Padding(padding: EdgeInsets.all(32.0), child: Center(child: CircularProgressIndicator()));
            }

            final places = snapshot.data ?? [];

            if (places.isEmpty) {
              return const Padding(
                padding: EdgeInsets.all(32.0),
                child: Center(child: Text('No han guardado lugares aún.\n¡Agrega un futuro destino!', textAlign: TextAlign.center, style: TextStyle(color: Colors.grey))),
              );
            }

            return ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: places.length,
              itemBuilder: (context, index) {
                final place = places[index];
                return Card(
                  margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                  elevation: 2,
                  child: ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Colors.pinkAccent,
                      child: Icon(Icons.place, color: Colors.white),
                    ),
                    title: Text(place['name'] ?? 'Sin nombre', style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(place['location_address'] ?? ''),
                    onTap: () async {
                      final lat = place['location_lat'];
                      final lng = place['location_lng'];
                      final name = Uri.encodeComponent(place['name'] ?? '');
                      if (lat != null && lng != null) {
                        // Google Maps specific URI schemes for better mobile experience
                        // On Android 'geo:' is often better, on iOS 'maps:' is standard.
                        // However, 'https://www.google.com/maps/search/?api=1&query=$lat,$lng' is the official cross-platform way.
                        // Let's use a more robust approach with fallback.
                        final googleMapsUrl = Uri.parse('https://www.google.com/maps/search/?api=1&query=$lat,$lng');
                        final appleMapsUrl = Uri.parse('http://maps.apple.com/?q=$name&ll=$lat,$lng');
                        
                        try {
                          if (await canLaunchUrl(googleMapsUrl)) {
                            await launchUrl(googleMapsUrl, mode: LaunchMode.externalApplication);
                          } else if (await canLaunchUrl(appleMapsUrl)) {
                            await launchUrl(appleMapsUrl, mode: LaunchMode.externalApplication);
                          } else {
                            // Fallback to browser if both fail
                            await launchUrl(googleMapsUrl, mode: LaunchMode.platformDefault);
                          }
                        } catch (e) {
                          // Final fallback
                          debugPrint('Could not launch maps: $e');
                        }
                      }
                    },
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit, color: Colors.blue),
                          onPressed: () async {
                            final result = await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => SavedPlaceFormScreen(
                                  relationshipId: relationshipId,
                                  existingPlace: place,
                                ),
                              ),
                            );
                            if (result == true) {
                              ref.read(refreshSavedPlacesProvider.notifier).state++;
                            }
                          },
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete, color: Colors.red),
                          onPressed: () async {
                            final confirm = await showDialog<bool>(
                              context: context,
                              builder: (context) => AlertDialog(
                                title: const Text('Eliminar Lugar'),
                                content: const Text('¿Estás seguro de que deseas eliminar este lugar de tu lista?'),
                                actions: [
                                  TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar', style: TextStyle(color: Colors.grey))),
                                  TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Eliminar', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold))),
                                ],
                              ),
                            );
                            if (confirm == true) {
                              try {
                                await supabase.from('saved_places').delete().eq('id', place['id']);
                                ref.read(refreshSavedPlacesProvider.notifier).state++;
                              } catch (e) {
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error al eliminar: $e')));
                                }
                              }
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
      ],
    );
  }
}

class SavedPlaceFormScreen extends ConsumerStatefulWidget {
  final int relationshipId;
  final Map<String, dynamic>? existingPlace;

  const SavedPlaceFormScreen({
    super.key,
    required this.relationshipId,
    this.existingPlace,
  });

  @override
  ConsumerState<SavedPlaceFormScreen> createState() => _SavedPlaceFormScreenState();
}

class _SavedPlaceFormScreenState extends ConsumerState<SavedPlaceFormScreen> {
  final _nameController = TextEditingController();
  final _addressController = TextEditingController();
  final _mapController = MapController();
  
  LatLng _mapCenter = const LatLng(0, 0);
  LatLng? _selectedLocation;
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
    if (widget.existingPlace != null) {
      _nameController.text = widget.existingPlace!['name'] ?? '';
      _addressController.text = widget.existingPlace!['location_address'] ?? '';
      final lat = widget.existingPlace!['location_lat'] as num?;
      final lng = widget.existingPlace!['location_lng'] as num?;
      if (lat != null && lng != null) {
        _selectedLocation = LatLng(lat.toDouble(), lng.toDouble());
        _mapCenter = _selectedLocation!;
      }
    } else {
      _getUserLocation();
    }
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
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    
    Completer<Iterable<Map<String, dynamic>>> completer = Completer();
    
    _debounce = Timer(const Duration(milliseconds: 1000), () async {
      final encodedQuery = Uri.encodeComponent('$query Chile');
      final url = Uri.parse('https://photon.komoot.io/api/?q=$encodedQuery&limit=5');
      try {
        final response = await http.get(url, headers: {'User-Agent': 'aplicacion_citas'});
        if (response.statusCode == 200) {
          final data = json.decode(response.body);
          final features = data['features'] as List<dynamic>;
          
          final results = features.map((f) {
            final props = f['properties'];
            final coords = f['geometry']['coordinates'];
            
            final name = props['name'] ?? '';
            final city = props['city'] ?? props['state'] ?? '';
            final display = [name, city].where((e) => e.toString().isNotEmpty).join(', ');

            return {
              'display_name': display.isEmpty ? 'Ubicación desconocida' : display,
              'lat': coords[1].toString(),
              'lon': coords[0].toString(),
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

  Future<void> _savePlace() async {
    if (_nameController.text.isEmpty || _selectedLocation == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Por favor ingresa un nombre y selecciona una ubicación')));
      return;
    }

    setState(() => _isLoading = true);

    try {
      final supabase = ref.read(supabaseClientProvider);

      if (widget.existingPlace != null) {
        await supabase.from('saved_places').update({
          'name': _nameController.text.trim(),
          'location_address': _addressController.text.trim().isEmpty ? 'Ubicación seleccionada en mapa' : _addressController.text.trim(),
          'location_lat': _selectedLocation!.latitude,
          'location_lng': _selectedLocation!.longitude,
        }).eq('id', widget.existingPlace!['id']);
      } else {
        await supabase.from('saved_places').insert({
          'relationship_id': widget.relationshipId,
          'name': _nameController.text.trim(),
          'location_address': _addressController.text.trim().isEmpty ? 'Ubicación seleccionada en mapa' : _addressController.text.trim(),
          'location_lat': _selectedLocation!.latitude,
          'location_lng': _selectedLocation!.longitude,
        });
      }

      if (mounted) {
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.existingPlace != null ? 'Editar Lugar' : 'Guardar Lugar')),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Nombre del lugar',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              Autocomplete<Map<String, dynamic>>(
                initialValue: TextEditingValue(text: _addressController.text),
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
                      urlTemplate: 'https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png',
                      subdomains: const ['a', 'b', 'c'],
                      userAgentPackageName: 'com.example.aplicacion_citas',
                      keepBuffer: 3,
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
              const SizedBox(height: 40),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancelar'),
                  ),
                  _isLoading
                    ? const CircularProgressIndicator()
                    : ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: Colors.pink, foregroundColor: Colors.white),
                        onPressed: _savePlace,
                        child: const Text('Guardar'),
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