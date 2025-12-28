import 'dart:async';
import 'dart:convert';
import 'dart:developer';
import 'dart:typed_data';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;

import '../../../../config/routes/app_routes.dart';
import '../../../../core/app_constants/local_cache_keys.dart';
import '../../../../core/helpers/shared_prefrences.dart';
import '../../../../core/utils/app_colors.dart';
import '../../../../core/utils/map_utils.dart';
import '../../../../core/error/exceptions.dart';
import '../../../../gen/assets.gen.dart';
import '../../../../generated/locale_keys.g.dart';
import '../../../../injection_container.dart';
import '../../../../shared_widgets/buttons/elevated_btn_widget.dart';
import '../../../../shared_widgets/custom_app_bar/custom_app_bar.dart';
import '../../../home_layout/presentation/pages/home_layout.dart';
import '../../../my_orders/presentation/manager/my_orders_cubit.dart';
import '../../../order_details/presentation/manager/order_details_cubit.dart';
import '../../domain/entities/all_product_entity.dart';

class DeliveryTrackScreen extends StatefulWidget {
  final OrderDetailsEntity order;
  final bool showBanner;

  const DeliveryTrackScreen({
    super.key,
    required this.order,
    this.showBanner = true,
  });


  @override
  State<DeliveryTrackScreen> createState() => _DeliveryTrackScreenState();
}

class _DeliveryTrackScreenState extends State<DeliveryTrackScreen> {
  GoogleMapController? _mapController;
  bool _isLoading = true;
  bool _hasError = false;
  String? _errorMessage;
  bool _isMapReady = false;

  // Keep a local, mutable copy so UI can rebuild independently of the route arg.
  late OrderDetailsEntity _order;

  Position? _currentPosition;
  Set<Polyline> _polylines = {};
  Set<Marker> _markers = {};
  Timer? _locationTimer;
  BitmapDescriptor? _bikeIcon;

  @override
  void initState() {
    super.initState();
    _order = widget.order;
    _bootstrap();
  }

  @override
  void dispose() {
    _locationTimer?.cancel();
    _mapController?.dispose();
    super.dispose();
  }

  /// Full bootstrap: ask for location, load assets/map, start posting location
  Future<void> _bootstrap() async {
    try {
      log('Starting bootstrap...');
      final ready = await _ensureLocationReady(context);
      if (!mounted) {
        log('Not mounted after location check');
        return;
      }

      if (!ready) {
        log('Location not ready');
        if (mounted) {
          setState(() {
            _isLoading = false;
            _hasError = true;
            _errorMessage = LocaleKeys.locationPermissionDenied.tr();
          });
        }
        return;
      }

      log('Loading bike icon...');
      await _loadBikeIcon();
      log('Loading map data...');
      await _loadMapData();
      log('Starting location posting...');
      _startLocationPosting();
      log('Bootstrap completed successfully');
    } catch (e, stackTrace) {
      log('Bootstrap error: $e');
      log('Stack trace: $stackTrace');
      if (mounted) {
        // Extract actual error message
        String errorMsg = '';
        if (e is ServerException) {
          errorMsg = e.message;
        } else {
          errorMsg = e.toString();
        }
        
        setState(() {
          _isLoading = false;
          _hasError = true;
          _errorMessage = errorMsg;
        });
      }
    }
  }

  /// Ask for services/permission and guide the user if needed
  Future<bool> _ensureLocationReady(BuildContext context) async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      final choice = await _askToEnableLocationServices(context);
      if (choice != true) return false;

      await Geolocator.openLocationSettings();
      await Future.delayed(const Duration(seconds: 1));

      if (!await Geolocator.isLocationServiceEnabled()) {
        _showToast(context, LocaleKeys.locationServiceDisabled.tr());
        return false;
      }
    }

    LocationPermission permission = await Geolocator.checkPermission();

    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      _showToast(context, LocaleKeys.locationPermissionDenied.tr());
      return false;
    }

    if (permission == LocationPermission.deniedForever) {
      final goSettings = await _askToOpenAppSettings(context);
      if (goSettings != true) return false;

      await Geolocator.openAppSettings();
      await Future.delayed(const Duration(seconds: 1));

      permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.deniedForever ||
          permission == LocationPermission.denied) {
        _showToast(context, LocaleKeys.locationPermissionPermanentlyDenied.tr());
        return false;
      }
    }

    return true;
  }

  Future<bool?> _askToEnableLocationServices(BuildContext context) {
    return showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(LocaleKeys.error.tr()),
        content: Text(LocaleKeys.locationServiceDisabled.tr()),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(LocaleKeys.cancel.tr()),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(LocaleKeys.ok.tr()),
          ),
        ],
      ),
    );
  }

  Future<bool?> _askToOpenAppSettings(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        backgroundColor: cs.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        contentPadding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
        titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
        title: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: cs.primary.withOpacity(0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.location_off_rounded, color: cs.primary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                LocaleKeys.error.tr(),
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 6),
            Text(
              LocaleKeys.locationPermissionPermanentlyDenied.tr(),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.textTheme.bodyMedium?.color?.withOpacity(0.85),
                height: 1.35,
              ),
            ),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: cs.secondaryContainer.withOpacity(0.45),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline_rounded, size: 18, color: cs.onSecondaryContainer),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      LocaleKeys.locationPermissionTip.tr(),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: cs.onSecondaryContainer,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        actions: [
          SizedBox(
            height: 44,
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: cs.outline.withOpacity(0.6)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () => Navigator.pop(context, false),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(LocaleKeys.cancel.tr(), style: theme.textTheme.labelLarge),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            height: 44,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: cs.primary,
                foregroundColor: cs.onPrimary,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () => Navigator.pop(context, true),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  LocaleKeys.ok.tr(),
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: cs.onPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showToast(BuildContext context, String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _loadBikeIcon() async {
    try {
      final ByteData byteData = await rootBundle.load('assets/images/bike_marker.png');
      final Uint8List bytes = byteData.buffer.asUint8List();

      final img.Image? originalImage = img.decodeImage(bytes);
      if (originalImage == null) {
        _bikeIcon = BitmapDescriptor.defaultMarker;
        return;
      }

      final img.Image resized = img.copyResize(originalImage, width: 100, height: 100);
      final Uint8List resizedBytes = Uint8List.fromList(img.encodePng(resized));
      _bikeIcon = BitmapDescriptor.fromBytes(resizedBytes);
    } catch (e) {
      log('Failed to load bike icon: $e');
      _bikeIcon = BitmapDescriptor.defaultMarker;
    }
  }

  void _startLocationPosting() {
    _locationTimer?.cancel();
    _locationTimer = Timer.periodic(const Duration(seconds: 10), (_) async {
      if (!await _tickPermissionOk()) return;

      try {
        final pos = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high,
        );

        if (!mounted) return;
        context.read<OrderDetailsCubit>().postDeliveryLocation(
          orderId: _order.id ?? 0,
          lat: pos.latitude.toString(),
          long: pos.longitude.toString(),
        );

        log('Posted location: ${pos.latitude}, ${pos.longitude}');
        _updateBikeMarker(LatLng(pos.latitude, pos.longitude));
      } catch (e) {
        log('getCurrentPosition (timer) failed: $e');
      }
    });
  }

  Future<bool> _tickPermissionOk() async {
    if (!await Geolocator.isLocationServiceEnabled()) return false;
    final p = await Geolocator.checkPermission();
    return p == LocationPermission.always || p == LocationPermission.whileInUse;
  }

  Future<void> _loadMapData() async {
    try {
      if (!mounted) return;

      // Try to get current position with timeout
      try {
        _currentPosition = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high,
          timeLimit: const Duration(seconds: 15),
        );
      } catch (e) {
        log('Failed to get current position: $e');
        // Try with lower accuracy as fallback
        try {
          _currentPosition = await Geolocator.getCurrentPosition(
            desiredAccuracy: LocationAccuracy.medium,
            timeLimit: const Duration(seconds: 10),
          );
        } catch (e2) {
          log('Failed to get position with medium accuracy: $e2');
          throw Exception('Unable to get current location. Please check GPS settings.');
        }
      }

      // Validate current position
      if (_currentPosition == null ||
          !MapUtils.isValidCoordinate(
              _currentPosition!.latitude, _currentPosition!.longitude)) {
        throw Exception('Invalid current position received');
      }

      final start = LatLng(_currentPosition!.latitude, _currentPosition!.longitude);

      // Validate destination coordinates
      final destLat = MapUtils.parseCoordinate(_order.address?.lat?.toString());
      final destLng = MapUtils.parseCoordinate(_order.address?.long?.toString());

      if (!MapUtils.isValidCoordinate(destLat, destLng)) {
        // If destination is invalid, at least show current location
        log('Invalid destination coordinates, showing only current location');
        _markers = {
          Marker(
            markerId: const MarkerId('start'),
            position: start,
            infoWindow: InfoWindow(title: LocaleKeys.yourLocation.tr()),
            icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
          ),
        };
        _updateBikeMarker(start);
        _polylines = {};

        if (!mounted) return;
        setState(() {
          _isLoading = false;
          _hasError = false;
          _errorMessage = null;
        });

        if (_mapController != null && _isMapReady) {
          await _mapController!.animateCamera(
            CameraUpdate.newLatLngZoom(start, 14.0),
          );
        }
        return;
      }

      final end = LatLng(destLat!, destLng!);

      // Fetch route with fallback
      List<LatLng> route;
      try {
        route = await _getStreetRoute(start, end);
      } catch (e) {
        log('Route fetch failed, using direct line: $e');
        route = [start, end];
      }

      _markers = {
        Marker(
          markerId: const MarkerId('start'),
          position: start,
          infoWindow: InfoWindow(title: LocaleKeys.yourLocation.tr()),
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
        ),
        Marker(
          markerId: const MarkerId('end'),
          position: end,
          infoWindow: InfoWindow(title: LocaleKeys.orderLocation.tr()),
        ),
      };

      _updateBikeMarker(start);

      _polylines = {
        Polyline(
          polylineId: const PolylineId('route'),
          color: AppColors.mainColor,
          width: 5,
          points: route,
          geodesic: true,
        ),
      };

      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _hasError = false;
        _errorMessage = null;
      });

      // Fit bounds to show route - wait a bit for map to be ready
      Future.delayed(const Duration(milliseconds: 500), () async {
        if (!mounted) return;
        if (_mapController != null && _isMapReady) {
          try {
            final bounds = MapUtils.boundsFromPoints([start, end]);
            if (bounds != null) {
              await _mapController!.animateCamera(
                CameraUpdate.newLatLngBounds(bounds, 100.0),
              );
            } else {
              await _mapController!.animateCamera(
                CameraUpdate.newLatLngZoom(start, 14.0),
              );
            }
          } catch (e) {
            log('Error animating camera: $e');
            // Try simple zoom as fallback
            try {
              await _mapController!.animateCamera(
                CameraUpdate.newLatLngZoom(start, 14.0),
              );
            } catch (e2) {
              log('Error with simple zoom: $e2');
            }
          }
        }
      });
    } catch (e) {
      log('loadMapData error: $e');
      if (!mounted) return;
      // Extract actual error message
      String errorMsg = '';
      if (e is ServerException) {
        errorMsg = e.message;
      } else {
        errorMsg = e.toString();
        // Clean up error message if it's too technical
        if (errorMsg.contains('location') && !errorMsg.contains('Could not find')) {
          errorMsg = 'Unable to get your location. Please enable GPS and try again.';
        }
      }
      
      setState(() {
        _isLoading = false;
        _hasError = true;
        _errorMessage = errorMsg;
      });
    }
  }

  void _updateBikeMarker(LatLng position) {
    final bikeMarker = Marker(
      markerId: const MarkerId('bike'),
      position: position,
      icon: _bikeIcon ?? BitmapDescriptor.defaultMarker,
      infoWindow: InfoWindow(title: LocaleKeys.yourLocation.tr()),
    );

    setState(() {
      _markers.removeWhere((m) => m.markerId == const MarkerId('bike'));
      _markers.add(bikeMarker);
    });

    _mapController?.animateCamera(CameraUpdate.newLatLng(position));
  }

  Future<List<LatLng>> _getStreetRoute(LatLng start, LatLng end) async {
    // Validate inputs
    if (!MapUtils.isValidLatLng(start) || !MapUtils.isValidLatLng(end)) {
      throw Exception('Invalid coordinates for route');
    }

    const apiKey =
        'eyJvcmciOiI1YjNjZTM1OTc4NTExMTAwMDFjZjYyNDgiLCJpZCI6ImFmYmUzODQ4YzA4YTRmY2RhODlkZjg1NzY3ZmZjZDRlIiwiaCI6Im11cm11cjY0In0=';

    final url = Uri.parse('https://api.openrouteservice.org/v2/directions/driving-car/geojson');

    try {
      final response = await http.post(
        url,
        headers: {
          'Authorization': apiKey,
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'coordinates': [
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

  @override
  Widget build(BuildContext context) {
    // Use current position if available, otherwise use destination, otherwise default
    double? initialLat = _currentPosition?.latitude;
    double? initialLng = _currentPosition?.longitude;
    
    if (initialLat == null || initialLng == null) {
      initialLat = MapUtils.parseCoordinate(_order.address?.lat?.toString());
      initialLng = MapUtils.parseCoordinate(_order.address?.long?.toString());
    }
    
    final initialCamera = MapUtils.safeCameraPosition(
      lat: initialLat ?? 0.0,
      lng: initialLng ?? 0.0,
      zoom: 14.0,
    );

    return WillPopScope(
      onWillPop: () async {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) =>   HomeLayout()),
              (route) => false,
        );
        return true;
      },
      child: Scaffold(
        bottomNavigationBar: Builder(
          builder: (context) {
            final cachedRole = getIt<CacheHelper>().getData(key: AppLocalCacheKey.role);
            // Only show "End Delivery" button for delivery persons, not managers
            if (cachedRole == 'delivery') {
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12),
                child: CustomElevatedButtonWidget(
                  btnWidth: double.infinity,
                  btnHeight: 50,
                  text: LocaleKeys.end_delivery.tr(),
                  onPressed: () {
                    context.read<MyOrdersCubit>().completeOrder(_order.id ?? 0, context);
                  },
                  textStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppColors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).primaryColor,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                  ),
                ),
              );
            }
            // Managers and other roles don't see the button
            return const SizedBox.shrink();
          },
        ),
        appBar: CustomAppBar(
          title: LocaleKeys.trackDelivery.tr(),
          onBackPressed: () => Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (_) =>   HomeLayout()),
                (route) => false,
          ),
        ),
        body: Stack(
          children: [
            GoogleMap(
              initialCameraPosition: initialCamera,
              onMapCreated: (controller) {
                log('Map created successfully');
                _mapController = controller;
                setState(() {
                  _isMapReady = true;
                });
                // If we already have markers, fit bounds
                if (_markers.isNotEmpty && _polylines.isNotEmpty) {
                  Future.delayed(const Duration(milliseconds: 300), () {
                    if (mounted) {
                      _fitBoundsToRoute();
                    }
                  });
                }
              },
              myLocationEnabled: true,
              myLocationButtonEnabled: true,
              zoomControlsEnabled: true,
              mapToolbarEnabled: false,
              markers: _markers,
              polylines: _polylines,
              mapType: MapType.normal,
            ),

            // Loading veil (kept under header so header stays visible)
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

            // Error state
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
                              _errorMessage = null;
                            });
                            _bootstrap();
                          },
                          child: Text(LocaleKeys.resend.tr()),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

             if (widget.showBanner)
              Positioned(
                top: 0,
                left: 16,
                right: 16,
                child: SafeArea(
                  bottom: false,
                  child: Container(
                    margin: const EdgeInsets.only(top: 16),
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
                                _order.delivery?.user?.name ?? '-',
                                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                                  fontSize: 16.sp,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.white,
                                ),
                              ),
                              SizedBox(height: 4.h),
                              Row(
                                children: [
                                  Assets.icons.homeIcon2.svg(color: AppColors.mainColor),
                                  SizedBox(width: 8.w),
                                  Expanded(
                                    child: Text(
                                      _order.delivery?.branch?.name ?? '-',
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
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
                              arguments: _order,
                            );
                          },
                          child: Assets.icons.ordersIcon.svg(width: 30.w, color: AppColors.white),
                        ),
                      ],
                    ),
                  ),
                ),
              ),          ],
        ),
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
