import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:easy_localization/easy_localization.dart';

import '../../../../generated/locale_keys.g.dart';
import '../../../../shared_widgets/custom_app_bar/custom_app_bar.dart';
import '../../../../core/utils/app_colors.dart';
import '../../../../core/utils/map_utils.dart';

class MapScreen extends StatefulWidget {
  final double latitude;
  final double longitude;

  const MapScreen({super.key, required this.latitude, required this.longitude});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  GoogleMapController? _mapController;
  bool _isMapReady = false;
  bool _hasError = false;
  String? _errorMessage;

  @override
  void dispose() {
    _mapController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Validate coordinates
    if (!MapUtils.isValidCoordinate(widget.latitude, widget.longitude)) {
      return Scaffold(
        appBar: CustomAppBar(
          onBackPressed: () => Navigator.pop(context),
          title: LocaleKeys.mapLocation.tr(),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.error_outline,
                  size: 64,
                  color: Colors.red,
                ),
                const SizedBox(height: 16),
                Text(
                  'Invalid location coordinates',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
                const SizedBox(height: 8),
                Text(
                  'The provided location coordinates are not valid.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Colors.grey,
                      ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final initialPosition = MapUtils.safeCameraPosition(
      lat: widget.latitude,
      lng: widget.longitude,
      zoom: 15.0,
    );

    final markerPosition = LatLng(widget.latitude, widget.longitude);

    return Scaffold(
      appBar: CustomAppBar(
        onBackPressed: () => Navigator.pop(context),
        title: LocaleKeys.mapLocation.tr(),
      ),
      body: Stack(
        children: [
          // Google Map
          GoogleMap(
            initialCameraPosition: initialPosition,
            onMapCreated: (controller) {
              setState(() {
                _mapController = controller;
                _isMapReady = true;
                _hasError = false;
              });
              // Animate to marker position
              controller.animateCamera(
                CameraUpdate.newLatLngZoom(markerPosition, 15.0),
              );
            },
            markers: {
              Marker(
                markerId: const MarkerId('orderLocation'),
                position: markerPosition,
                infoWindow: InfoWindow(title: LocaleKeys.deliveryLocation.tr()),
              ),
            },
            zoomControlsEnabled: true,
            mapToolbarEnabled: false,
            mapType: MapType.normal,
          ),

          // Loading overlay
          if (!_isMapReady && !_hasError)
            Container(
              color: Colors.white.withOpacity(0.8),
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircularProgressIndicator(
                      color: AppColors.mainColor,
                      strokeWidth: 3,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Loading...',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
            ),

          // Error overlay
          if (_hasError)
            Container(
              color: Colors.white.withOpacity(0.9),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.error_outline,
                        size: 64,
                        color: Colors.red,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        _errorMessage ?? 'An error occurred while loading the map.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                      const SizedBox(height: 24),
                      ElevatedButton(
                        onPressed: () {
                          setState(() {
                            _isMapReady = false;
                            _hasError = false;
                          });
                          // Rebuild will trigger onMapCreated again
                        },
                        child: Text(LocaleKeys.resend.tr()),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
