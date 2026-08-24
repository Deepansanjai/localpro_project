import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../core/models/localpro_models.dart';
import '../../../core/services/location_service.dart';
import '../../../core/services/firebase_metrics_service.dart';
import '../../../core/services/session_persistence_service.dart';

/// Interactive Google Maps Location Selector for LocalPro.
/// Features:
/// 1) Live GPS position detection with "Location Disabled" pop-up dialog.
/// 2) Dedicated Pincode Space with automatic Area/City/State auto-fill.
/// 3) Google Maps center pin location picker ("Drag Map to Adjust").
/// 4) Manual address & search input mode.
class CustomerLocationPickerScreen extends StatefulWidget {
  final String userId;
  final UserAddress? initialAddress;

  const CustomerLocationPickerScreen({
    super.key,
    required this.userId,
    this.initialAddress,
  });

  @override
  State<CustomerLocationPickerScreen> createState() => _CustomerLocationPickerScreenState();
}

class _CustomerLocationPickerScreenState extends State<CustomerLocationPickerScreen> {
  final Completer<GoogleMapController> _mapControllerCompleter = Completer();
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _manualAddressController = TextEditingController();
  final TextEditingController _pincodeController = TextEditingController();
  final TextEditingController _houseNoController = TextEditingController();
  final TextEditingController _landmarkController = TextEditingController();

  LatLng _currentCenter = const LatLng(LocationService.defaultLat, LocationService.defaultLng);
  String _formattedAddress = 'Fetching address...';
  String _city = 'Bengaluru';
  String _state = 'Karnataka';
  String _postalCode = '560034';
  String _selectedLabel = 'Home';
  bool _isGeocoding = false;
  bool _isFetchingGPS = false;
  bool _usedGPS = false;
  bool _isManualInputMode = false;
  bool _isPincodeLookingUp = false;

  List<Map<String, dynamic>> _placePredictions = [];
  Timer? _debounceTimer;

  @override
  void initState() {
    super.initState();
    if (widget.initialAddress != null) {
      _currentCenter = LatLng(widget.initialAddress!.latitude, widget.initialAddress!.longitude);
      _formattedAddress = widget.initialAddress!.formattedAddress;
      _manualAddressController.text = _formattedAddress;
      _city = widget.initialAddress!.city;
      _state = widget.initialAddress!.state;
      _postalCode = widget.initialAddress!.postalCode;
      _pincodeController.text = _postalCode;
      _selectedLabel = widget.initialAddress!.label;
    } else {
      _fetchGPSLocation();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _manualAddressController.dispose();
    _pincodeController.dispose();
    _houseNoController.dispose();
    _landmarkController.dispose();
    _debounceTimer?.cancel();
    super.dispose();
  }

  /// Check GPS Status & Fetch Live Location
  Future<void> _fetchGPSLocation() async {
    final isGpsEnabled = await LocationService().isLocationServiceEnabled();
    if (!isGpsEnabled) {
      if (mounted) {
        _showLocationDisabledDialog();
      }
      return;
    }

    setState(() {
      _isFetchingGPS = true;
      _usedGPS = false;
    });

    final pos = await LocationService().getCurrentPosition();
    if (mounted) {
      setState(() => _isFetchingGPS = false);
      if (pos != null) {
        final newCenter = LatLng(pos.latitude, pos.longitude);
        _animateMapToLocation(newCenter);
        await _performReverseGeocode(newCenter);
        if (!mounted) return;
        setState(() => _usedGPS = true);

        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Row(
            children: [
              Icon(Icons.gps_fixed, color: Colors.white, size: 18),
              SizedBox(width: 8),
              Text('Live GPS Location Detected Successfully!'),
            ],
          ),
          backgroundColor: Color(0xFF059669),
          duration: Duration(seconds: 2),
        ));
      } else {
        _showLocationDisabledDialog();
      }
    }
  }

  /// Show Location Disabled Dialog Pop-Up
  void _showLocationDisabledDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.location_off, color: Color(0xFFDC2626), size: 28),
            SizedBox(width: 10),
            Text('Location Services Disabled', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          ],
        ),
        content: const Text(
          'Your device location/GPS is currently turned off. Please turn ON location services on your device to use your live location, or enter your address manually.',
          style: TextStyle(fontSize: 13, color: Color(0xFF475569)),
        ),
        actions: [
          TextButton(
            child: const Text('Enter Manually', style: TextStyle(color: Color(0xFF64748B), fontWeight: FontWeight.bold)),
            onPressed: () {
              Navigator.pop(ctx);
              setState(() {
                _isManualInputMode = true;
              });
            },
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0B1953),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            icon: const Icon(Icons.settings, size: 16),
            label: const Text('Turn ON Location', style: TextStyle(fontWeight: FontWeight.bold)),
            onPressed: () async {
              Navigator.pop(ctx);
              await LocationService().openLocationSettings();
            },
          ),
        ],
      ),
    );
  }

  Future<void> _animateMapToLocation(LatLng target) async {
    _currentCenter = target;
    final controller = await _mapControllerCompleter.future;
    controller.animateCamera(CameraUpdate.newLatLngZoom(target, 16.5));
  }

  /// Automatic Pincode Space Lookup (6-Digit Auto Fill)
  Future<void> _onPincodeChanged(String val) async {
    final cleanPin = val.trim().replaceAll(RegExp(r'[^0-9]'), '');
    if (cleanPin.length == 6) {
      FocusScope.of(context).unfocus();
      setState(() => _isPincodeLookingUp = true);

      final addr = await LocationService().lookupPincode(cleanPin);
      if (mounted) {
        setState(() => _isPincodeLookingUp = false);
        if (addr != null) {
          _postalCode = cleanPin;
          _formattedAddress = addr.formattedAddress;
          _manualAddressController.text = addr.formattedAddress;
          _city = addr.city;
          _state = addr.state;

          final newCenter = LatLng(addr.latitude, addr.longitude);
          _animateMapToLocation(newCenter);

          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Pincode $cleanPin Auto-filled: ${addr.city}, ${addr.state}'),
            backgroundColor: const Color(0xFF059669),
            duration: const Duration(seconds: 2),
          ));
        }
      }
    }
  }

  void _onSearchChanged(String query) {
    _debounceTimer?.cancel();
    if (query.trim().isEmpty) {
      setState(() {
        _placePredictions = [];
      });
      return;
    }

    _debounceTimer = Timer(const Duration(milliseconds: 300), () async {
      final predictions = await LocationService().searchPlaces(query);
      if (mounted) {
        setState(() {
          _placePredictions = predictions;
        });
      }
    });
  }

  Future<void> _selectPlace(Map<String, dynamic> place) async {
    FocusScope.of(context).unfocus();
    setState(() {
      _placePredictions = [];
      _searchController.text = place['mainText'] as String? ?? '';
      _usedGPS = false;
    });

    if (place.containsKey('lat') && place.containsKey('lng')) {
      final latLng = LatLng(place['lat'] as double, place['lng'] as double);
      _animateMapToLocation(latLng);
      _performReverseGeocode(latLng);
    } else if (place.containsKey('placeId')) {
      final details = await LocationService().getPlaceDetails(place['placeId'] as String);
      if (details != null && mounted) {
        final latLng = LatLng(details.latitude, details.longitude);
        _animateMapToLocation(latLng);
        setState(() {
          _formattedAddress = details.formattedAddress;
          _manualAddressController.text = details.formattedAddress;
          _city = details.city;
          _state = details.state;
          _postalCode = details.postalCode;
          _pincodeController.text = details.postalCode;
        });
      }
    }
  }

  Future<void> _performReverseGeocode(LatLng location) async {
    setState(() => _isGeocoding = true);
    final addr = await LocationService().reverseGeocode(location.latitude, location.longitude);
    if (mounted) {
      setState(() {
        _isGeocoding = false;
        _formattedAddress = addr.formattedAddress;
        _manualAddressController.text = addr.formattedAddress;
        _city = addr.city.isNotEmpty ? addr.city : 'Bengaluru';
        _state = addr.state.isNotEmpty ? addr.state : 'Karnataka';
        _postalCode = addr.postalCode.isNotEmpty ? addr.postalCode : '560034';
        _pincodeController.text = _postalCode;
      });
    }
  }

  Future<void> _confirmAndSaveAddress() async {
    String baseAddress = _manualAddressController.text.trim();
    if (baseAddress.isEmpty) {
      baseAddress = _formattedAddress;
    }

    final houseNo = _houseNoController.text.trim();
    final landmark = _landmarkController.text.trim();
    final pincode = _pincodeController.text.trim();

    String finalAddress = baseAddress;
    if (houseNo.isNotEmpty) {
      finalAddress = '$houseNo, $finalAddress';
    }
    if (landmark.isNotEmpty) {
      finalAddress = '$finalAddress (Near $landmark)';
    }
    if (pincode.isNotEmpty && !finalAddress.contains(pincode)) {
      finalAddress = '$finalAddress - $pincode';
    }

    final selectedAddress = UserAddress(
      id: widget.initialAddress?.id ?? 'addr_${DateTime.now().millisecondsSinceEpoch}',
      label: _selectedLabel,
      formattedAddress: finalAddress,
      city: _city,
      state: _state,
      postalCode: pincode.isNotEmpty ? pincode : _postalCode,
      latitude: _currentCenter.latitude,
      longitude: _currentCenter.longitude,
      isDefault: true,
    );

    // Save to Firebase & local storage
    await FirebaseMetricsService().saveUserAddress(
      uid: widget.userId,
      label: _selectedLabel,
      fullAddress: finalAddress,
    );
    await SessionPersistenceService.instance.saveUserProfileFields(
      uid: widget.userId,
      location: finalAddress,
    );
    await FirebaseMetricsService().updateUserProfile(
      uid: widget.userId,
      location: finalAddress,
    );

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Address Saved as $_selectedLabel!'),
        backgroundColor: const Color(0xFF059669),
      ));
      Navigator.pop(context, selectedAddress);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // 1. Full-screen Google Map
          GoogleMap(
            initialCameraPosition: CameraPosition(
              target: _currentCenter,
              zoom: 16.0,
            ),
            onMapCreated: (controller) => _mapControllerCompleter.complete(controller),
            onCameraMove: (position) {
              _currentCenter = position.target;
            },
            onCameraIdle: () {
              _performReverseGeocode(_currentCenter);
            },
            myLocationEnabled: true,
            myLocationButtonEnabled: false,
            zoomControlsEnabled: false,
            compassEnabled: true,
          ),

          // 2. Center Pin Marker (Drag Map to Adjust)
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0B1953),
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 6)],
                  ),
                  child: Text(
                    _usedGPS ? '📍 Live GPS Center' : 'Drag Map to Adjust',
                    style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                ),
                const Icon(
                  Icons.location_on,
                  size: 44,
                  color: Color(0xFFDC2626),
                ),
                const SizedBox(height: 36),
              ],
            ),
          ),

          // 3. Top Mode Chooser Bar (Use Live GPS vs Search Address)
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: Colors.white,
                        child: IconButton(
                          icon: const Icon(Icons.arrow_back, color: Color(0xFF0F172A)),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ),
                      const SizedBox(width: 8),

                      // Button 1: Use Live GPS
                      Expanded(
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _usedGPS ? const Color(0xFF059669) : Colors.white,
                            foregroundColor: _usedGPS ? Colors.white : const Color(0xFF0B1953),
                            elevation: 4,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          icon: _isFetchingGPS
                              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF0B1953)))
                              : Icon(Icons.my_location, size: 18, color: _usedGPS ? Colors.white : const Color(0xFF0B1953)),
                          label: Text(
                            _usedGPS ? 'Live GPS Active' : 'Use Live GPS',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                            maxLines: 1,
                          ),
                          onPressed: _fetchGPSLocation,
                        ),
                      ),
                      const SizedBox(width: 8),

                      // Button 2: Search Address Mode
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _isManualInputMode ? const Color(0xFF0B1953) : Colors.white,
                          foregroundColor: _isManualInputMode ? Colors.white : const Color(0xFF0F172A),
                          elevation: 4,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        icon: const Icon(Icons.search, size: 18),
                        label: Text(
                          _isManualInputMode ? 'Search On' : 'Search Address',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                        ),
                        onPressed: () {
                          setState(() => _isManualInputMode = !_isManualInputMode);
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // Search Address Input Field
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 10, offset: const Offset(0, 4)),
                      ],
                    ),
                    child: TextField(
                      controller: _searchController,
                      onChanged: _onSearchChanged,
                      decoration: InputDecoration(
                        hintText: 'Type address, house no, street, area, landmark...',
                        hintStyle: const TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
                        prefixIcon: const Icon(Icons.search, color: Color(0xFF0B1953)),
                        suffixIcon: _searchController.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear, size: 18),
                                onPressed: () {
                                  _searchController.clear();
                                  _onSearchChanged('');
                                },
                              )
                            : null,
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      ),
                    ),
                  ),

                  // Autocomplete Search Predictions Overlay
                  if (_placePredictions.isNotEmpty)
                    Container(
                      margin: const EdgeInsets.only(top: 8),
                      constraints: const BoxConstraints(maxHeight: 220),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: [
                          BoxShadow(color: Colors.black.withValues(alpha: 0.15), blurRadius: 12, offset: const Offset(0, 4)),
                        ],
                      ),
                      child: ListView.separated(
                        shrinkWrap: true,
                        padding: EdgeInsets.zero,
                        itemCount: _placePredictions.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final place = _placePredictions[index];
                          return ListTile(
                            dense: true,
                            leading: const Icon(Icons.location_on_outlined, color: LocalProColors.primary),
                            title: Text(place['mainText'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                            subtitle: Text(place['secondaryText'] ?? '', style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                            onTap: () => _selectPlace(place),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),

          // 4. Floating GPS Location Button
          Positioned(
            right: 16,
            bottom: 370,
            child: FloatingActionButton(
              heroTag: 'gps_fab_btn',
              backgroundColor: Colors.white,
              foregroundColor: const Color(0xFF0B1953),
              onPressed: _fetchGPSLocation,
              child: _isFetchingGPS
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                  : const Icon(Icons.my_location, size: 26),
            ),
          ),

          // 5. Bottom Sheet: Selected Service Location Details & Pincode Space
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                boxShadow: [
                  BoxShadow(color: Colors.black12, blurRadius: 16, offset: Offset(0, -4)),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        _usedGPS ? Icons.gps_fixed : Icons.edit_location_alt,
                        color: _usedGPS ? const Color(0xFF059669) : const Color(0xFFDC2626),
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _usedGPS ? 'Live GPS Location' : 'Selected Service Location',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFF0F172A),
                            ),
                      ),
                      const Spacer(),
                      if (_isGeocoding || _isPincodeLookingUp)
                        const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // Street / Area Address Input
                  TextField(
                    controller: _manualAddressController,
                    maxLines: 2,
                    style: const TextStyle(fontSize: 13, color: Color(0xFF0F172A), fontWeight: FontWeight.w600),
                    decoration: InputDecoration(
                      labelText: 'Street / Area Address',
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Particular Space for Pincode Auto-Fill & House No
                  Row(
                    children: [
                      // Dedicated Pincode Input Space
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: _pincodeController,
                          keyboardType: TextInputType.number,
                          maxLength: 6,
                          onChanged: _onPincodeChanged,
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF0B1953)),
                          decoration: InputDecoration(
                            labelText: 'Pincode Space',
                            hintText: 'e.g. 560034',
                            counterText: '',
                            prefixIcon: const Icon(Icons.pin_drop_outlined, size: 16, color: Color(0xFF0B1953)),
                            filled: true,
                            fillColor: const Color(0xFFEFF6FF),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Flat / House No
                      Expanded(
                        flex: 3,
                        child: TextField(
                          controller: _houseNoController,
                          style: const TextStyle(fontSize: 12),
                          decoration: InputDecoration(
                            labelText: 'Flat / House No.',
                            hintText: 'e.g. Flat 302',
                            filled: true,
                            fillColor: const Color(0xFFF8FAFC),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // Landmark Input
                  TextField(
                    controller: _landmarkController,
                    style: const TextStyle(fontSize: 12),
                    decoration: InputDecoration(
                      labelText: 'Landmark (Optional)',
                      hintText: 'e.g. Near Park / Opposite Metro',
                      prefixIcon: const Icon(Icons.flag_outlined, size: 16, color: Color(0xFF64748B)),
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Address Label Selector
                  Row(
                    children: [
                      const Text('Save As: ', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF475569))),
                      const SizedBox(width: 8),
                      _buildLabelChip('Home', Icons.home),
                      const SizedBox(width: 6),
                      _buildLabelChip('Work', Icons.work),
                      const SizedBox(width: 6),
                      _buildLabelChip('Other', Icons.location_city),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Confirm & Save Location Button
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0B1953),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: _confirmAndSaveAddress,
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.check_circle_outline, size: 20),
                          SizedBox(width: 8),
                          Text('Confirm & Save Location', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLabelChip(String label, IconData icon) {
    final isSelected = _selectedLabel == label;
    return ChoiceChip(
      avatar: Icon(icon, size: 14, color: isSelected ? Colors.white : const Color(0xFF0B1953)),
      label: Text(label, style: TextStyle(fontSize: 11, color: isSelected ? Colors.white : const Color(0xFF0F172A))),
      selected: isSelected,
      selectedColor: const Color(0xFF0B1953),
      backgroundColor: const Color(0xFFF1F5F9),
      onSelected: (selected) {
        if (selected) setState(() => _selectedLabel = label);
      },
    );
  }
}
