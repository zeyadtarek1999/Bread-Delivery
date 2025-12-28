import 'dart:async';
import 'dart:convert';
import 'dart:developer';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:http/http.dart' as http;

import '../../../../config/routes/app_routes.dart';
import '../../../../gen/assets.gen.dart';
import '../../../../generated/locale_keys.g.dart';
import '../../../../shared_widgets/custom_app_bar/custom_app_bar.dart';
import '../../../../core/utils/app_colors.dart';
import '../../../../core/utils/map_utils.dart';
import '../../../../core/error/exceptions.dart';
import '../../../order_details/domain/entities/delivery_location_entity.dart';
import '../../../order_details/presentation/manager/order_details_cubit.dart';
import '../../domain/entities/all_product_entity.dart';
import 'package:image/image.dart' as img;

class ManagerTrackDeliveryScreen extends StatefulWidget {
  final OrderDetailsEntity order;


  const ManagerTrackDeliveryScreen({
    super.key,
    required this.order
  });

  @override
  State<ManagerTrackDeliveryScreen> createState() => _ManagerTrackDeliveryScreenState();
}

class _ManagerTrackDeliveryScreenState extends State<ManagerTrackDeliveryScreen> {
  GoogleMapController? _mapController;
  bool _isLoading = true;
  bool _hasError = false;
  String? _errorMessage;
  Timer? _locationTimer;
  Set<Polyline> _polylines = {};
  Set<Marker> _markers = {};
  BitmapDescriptor? _bikeIcon;
  bool _isMapReady = false;

  @override
  void initState() {
    super.initState();
    _initializeMap();
  }

  @override
  void dispose() {
    _locationTimer?.cancel();
    _mapController?.dispose();
    super.dispose();
  }

  Future<void> _initializeMap() async {
    try {
      await _loadBikeIcon();
      await _fetchAndDisplayLocation();
      _startPollingLocation();
    } catch (e) {
      log('Error initializing map: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
          _hasError = true;
          // Extract actual error message
          if (e is ServerException) {
            _errorMessage = e.message;
          } else {
            _errorMessage = e.toString();
          }
        });
      }
    }
  }

  Future<void> _loadBikeIcon() async {
    try {
      final ByteData byteData =
          await rootBundle.load('assets/images/bike_marker.png');
      final Uint8List bytes = byteData.buffer.asUint8List();

      final img.Image? originalImage = img.decodeImage(bytes);
      if (originalImage == null) {
        _bikeIcon = BitmapDescriptor.defaultMarker;
        return;
      }

      final img.Image resized =
          img.copyResize(originalImage, width: 100, height: 100);

      final Uint8List resizedBytes = Uint8List.fromList(img.encodePng(resized));
      _bikeIcon = BitmapDescriptor.fromBytes(resizedBytes);
    } catch (e) {
      log('Failed to load bike icon: $e');
      _bikeIcon = BitmapDescriptor.defaultMarker;
    }
  }

  void _startPollingLocation() {
    _locationTimer = Timer.periodic(const Duration(minutes: 1), (_) async {
      _fetchAndDisplayLocation();
    });
  }

  Future<void> _fetchAndDisplayLocation() async {
    try {
      if (!mounted) return;

      final deliveryLocation = await context.read<OrderDetailsCubit>().getDeliveryLocation(
        widget.order.delivery?.user?.id ?? 0,
      );

      // Validate coordinates
      final currentLat = MapUtils.parseCoordinate(deliveryLocation.current.lat);
      final currentLng = MapUtils.parseCoordinate(deliveryLocation.current.long);
      final destLat = MapUtils.parseCoordinate(deliveryLocation.destination.lat);
      final destLng = MapUtils.parseCoordinate(deliveryLocation.destination.long);

      if (!MapUtils.isValidCoordinate(currentLat, currentLng) ||
          !MapUtils.isValidCoordinate(destLat, destLng)) {
        throw Exception('Invalid coordinates received');
      }

      final currentLatLng = LatLng(currentLat!, currentLng!);
      final destinationLatLng = LatLng(destLat!, destLng!);

      // Fetch route
      List<LatLng> routePoints;
      try {
        routePoints = await _getStreetRoute(currentLatLng, destinationLatLng);
      } catch (e) {
        log('Route fetch failed, using direct line: $e');
        // Fallback to direct line if route fails
        routePoints = [currentLatLng, destinationLatLng];
      }

      final bikeMarker = Marker(
        markerId: const MarkerId('bike'),
        position: currentLatLng,
        icon: _bikeIcon ?? BitmapDescriptor.defaultMarker,
        infoWindow: InfoWindow(title: LocaleKeys.currentLocation.tr()),
      );

      final endMarker = Marker(
        markerId: const MarkerId('end'),
        position: destinationLatLng,
        infoWindow: InfoWindow(title: LocaleKeys.deliveryLocation.tr()),
      );

      if (!mounted) return;

      setState(() {
        _markers = {bikeMarker, endMarker};
        _polylines = {
          Polyline(
            polylineId: const PolylineId('route'),
            color: AppColors.mainColor,
            width: 5,
            points: routePoints,
            geodesic: true,
          ),
        };
        _isLoading = false;
        _hasError = false;
        _errorMessage = null;
      });

      // Fit bounds to show both markers
      if (_mapController != null && _isMapReady) {
        final bounds = MapUtils.boundsFromPoints([currentLatLng, destinationLatLng]);
        if (bounds != null) {
          await _mapController!.animateCamera(
            CameraUpdate.newLatLngBounds(bounds, 100.0),
          );
        } else {
          await _mapController!.animateCamera(
            CameraUpdate.newLatLngZoom(currentLatLng, 14.0),
          );
        }
      }
    } catch (e) {
      log('Error fetching delivery location: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
          _hasError = true;
        });
        
        // Extract the actual error message from the exception
        String errorMessage = '';
        if (e is ServerException) {
          errorMessage = e.message;
        } else {
          errorMessage = e.toString();
          // Try to extract message from string representation
          if (errorMessage.contains('Could not find location')) {
            errorMessage = 'Could not find location for this delivery agent';
          } else if (errorMessage.contains('msg:')) {
            // Extract message from error string
            final match = RegExp(r'msg[:\s]+"([^"]+)"').firstMatch(errorMessage);
            if (match != null) {
              errorMessage = match.group(1) ?? errorMessage;
            }
          }
        }
        
        // Show professional error dialog with actual API error message
        _showProfessionalErrorDialog(
          context,
          title: LocaleKeys.error.tr(),
          message: errorMessage.isNotEmpty ? errorMessage : 'An error occurred. Please try again.',
        );
      }
    }
  }

  Future<List<LatLng>> _getStreetRoute(LatLng start, LatLng end) async {
    // Validate inputs
    if (!MapUtils.isValidLatLng(start) || !MapUtils.isValidLatLng(end)) {
      throw Exception('Invalid coordinates for route');
    }

    const apiKey = 'eyJvcmciOiI1YjNjZTM1OTc4NTExMTAwMDFjZjYyNDgiLCJpZCI6ImFmYmUzODQ4YzA4YTRmY2RhODlkZjg1NzY3ZmZjZDRlIiwiaCI6Im11cm11cjY0In0=';
    final url = Uri.parse('https://api.openrouteservice.org/v2/directions/driving-car/geojson');

    try {
      final response = await http.post(
        url,
        headers: {
          'Authorization': apiKey,
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          "coordinates": [
            [start.longitude, start.latitude],
            [end.longitude, end.latitude],
          ]
        }),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['features'] != null &&
            data['features'].isNotEmpty &&
            data['features'][0]['geometry'] != null &&
            data['features'][0]['geometry']['coordinates'] != null) {
          final coords = data['features'][0]['geometry']['coordinates'] as List;
          if (coords.isNotEmpty) {
            return coords
                .map<LatLng>((c) => LatLng(
                      (c[1] as num).toDouble(),
                      (c[0] as num).toDouble(),
                    ))
                .toList();
          }
        }
        throw Exception('Invalid route data received');
      } else {
        throw Exception('Failed to fetch route: ${response.statusCode}');
      }
    } catch (e) {
      log('Route API error: $e');
      rethrow;
    }
  }

  void _showErrorDialog(BuildContext context, String message) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(LocaleKeys.error.tr()),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(LocaleKeys.ok.tr()),
          )
        ],
      ),
    );
  }


  void _showProfessionalErrorDialog(
    BuildContext context, {
    required String title,
    required String message,
  }) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        backgroundColor: cs.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        contentPadding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
        titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
        title: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: Colors.orange.withOpacity(0.15),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.info_outline_rounded,
                color: Colors.orange.shade700,
                size: 28,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                title,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: cs.onSurface,
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              message,
              style: theme.textTheme.bodyMedium?.copyWith(
                height: 1.5,
                color: cs.onSurface.withOpacity(0.87),
              ),
            ),
          ],
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        actions: [
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: cs.primary,
                foregroundColor: cs.onPrimary,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () {
                Navigator.pop(context);
                // Retry fetching location
                _fetchAndDisplayLocation();
              },
              child: Text(
                LocaleKeys.retry.tr(),
                style: theme.textTheme.labelLarge?.copyWith(
                  color: cs.onPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: cs.outline.withOpacity(0.5)),
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () => Navigator.pop(context),
              child: Text(
                LocaleKeys.ok.tr(),
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Get safe coordinates
    final lat = MapUtils.parseCoordinate(widget.order.address?.lat?.toString());
    final lng = MapUtils.parseCoordinate(widget.order.address?.long?.toString());
    final initialCamera = MapUtils.safeCameraPosition(
      lat: lat ?? 0.0,
      lng: lng ?? 0.0,
      zoom: 14.0,
    );

    return Scaffold(
      appBar: CustomAppBar(
        title: LocaleKeys.trackDelivery.tr(),
        onBackPressed: () => Navigator.pop(context),
      ),
      body: Stack(
        children: [
          GoogleMap(
            initialCameraPosition: initialCamera,
            onMapCreated: (controller) {
              _mapController = controller;
              setState(() {
                _isMapReady = true;
              });
              // If we already have markers, fit bounds
              if (_markers.isNotEmpty && _polylines.isNotEmpty) {
                _fitBoundsToRoute();
              }
            },
            myLocationEnabled: false,
            myLocationButtonEnabled: false,
            zoomControlsEnabled: true,
            mapToolbarEnabled: false,
            markers: _markers,
            polylines: _polylines,
            mapType: MapType.normal,
          ),
          if (_isLoading)
            Container(
              color: Colors.white.withOpacity(0.8),
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const CircularProgressIndicator(),
                    SizedBox(height: 16.h),
                    Text(
                      'Loading...',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
            ),
          if (_hasError && !_isLoading)
            Container(
              color: Colors.white.withOpacity(0.9),
              child: Center(
                child: Padding(
                  padding: EdgeInsets.all(24.w),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.error_outline,
                        size: 64.w,
                        color: Colors.red,
                      ),
                      SizedBox(height: 16.h),
                      Text(
                        _errorMessage ?? LocaleKeys.error.tr(),
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                      SizedBox(height: 24.h),
                      ElevatedButton(
                        onPressed: () {
                          setState(() {
                            _isLoading = true;
                            _hasError = false;
                          });
                          _fetchAndDisplayLocation();
                        },
                        child: Text(LocaleKeys.resend.tr()),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          Positioned(
            top: 16,
            left: 16,
            right: 16,
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
              decoration: BoxDecoration(
                color: AppColors.containerColor,
                borderRadius: BorderRadius.circular(15.r),
              ),
              child: Row(
                children: [
                  Assets.icons.delivary.svg(width: 45.w, height: 45.w),
                  SizedBox(width: 10.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.order.delivery?.user?.name ?? '-',
                          style:
                          Theme.of(context).textTheme.bodyLarge?.copyWith(
                            fontSize: 16.sp,
                            fontWeight: FontWeight.w500,
                            color: AppColors.white,
                          ),
                        ),
                        SizedBox(height: 4.h),
                        Row(
                          children: [
                            Assets.icons.homeIcon2
                                .svg(color: AppColors.mainColor),
                            SizedBox(width: 8.w),
                            Expanded(
                              child: Text(
                                widget.order.delivery!.branch!.name!,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(
                                  fontSize: 12.sp,
                                  fontWeight: FontWeight.w300,
                                  color: AppColors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  GestureDetector(
                      onTap: () {
                        Navigator.pushNamed(
                          context,
                          AppRoutes.myOrderDetailsDeliveryScreen,
                          arguments: widget.order,
                        );
                      },
                      child: Assets.icons.ordersIcon
                          .svg(width: 30.w, color: AppColors.white)),
                ],
              ),
            ),
          ),

        ],
      ),
    );
  }

  Future<void> _fitBoundsToRoute() async {
    if (_mapController == null || !_isMapReady) return;

    try {
      final allPoints = <LatLng>[];
      for (final marker in _markers) {
        if (MapUtils.isValidLatLng(marker.position)) {
          allPoints.add(marker.position);
        }
      }
      for (final polyline in _polylines) {
        for (final point in polyline.points) {
          if (MapUtils.isValidLatLng(point)) {
            allPoints.add(point);
          }
        }
      }

      if (allPoints.isNotEmpty) {
        final bounds = MapUtils.boundsFromPoints(allPoints);
        if (bounds != null) {
          await _mapController!.animateCamera(
            CameraUpdate.newLatLngBounds(bounds, 100.0),
          );
        }
      }
    } catch (e) {
      log('Error fitting bounds: $e');
    }
  }
}
