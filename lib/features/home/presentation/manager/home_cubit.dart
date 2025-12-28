import 'dart:developer';

import 'package:bakeDelivary/core/enum/alert_enum.dart';
import 'package:bakeDelivary/features/home/domain/entities/all_product_entity.dart';
import 'package:bakeDelivary/features/home/domain/use_cases/fetch_processing_orders_uc.dart';
import 'package:bakeDelivary/features/home/domain/use_cases/update_order_status_uc.dart';
import 'package:bakeDelivary/features/on_boarding/presentation/pages/on_boarding_screen.dart';
import 'package:bloc/bloc.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:bakeDelivary/app.dart';
import 'package:bakeDelivary/core/helpers/cart_sql.dart';
import 'package:bakeDelivary/core/helpers/shared_prefrences.dart';
import 'package:bakeDelivary/core/utils/app_colors.dart';
import 'package:bakeDelivary/features/addresses/domain/use_cases/get_user_address_uc.dart';
import 'package:bakeDelivary/features/addresses/presentation/widgets/add_new_address_bottom_sheet.dart';
import 'package:bakeDelivary/features/home/domain/entities/products_entity.dart';
import 'package:bakeDelivary/features/home/domain/use_cases/get_products_uc.dart';
import 'package:bakeDelivary/features/home/presentation/widgets/time_restriction_dialog_widget.dart';
import 'package:bakeDelivary/features/on_boarding/domain/entities/setting_entity.dart';
import 'package:bakeDelivary/injection_container.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:geolocator/geolocator.dart';
import 'package:meta/meta.dart';

import '../../../../core/app_constants/local_cache_keys.dart';
import '../../../../core/services/alert_service.dart';
import '../../../../generated/locale_keys.g.dart';
import '../../../addresses/domain/entities/user_address_entity.dart';
import '../../../home_layout/presentation/pages/home_layout.dart';
import '../../../my_orders/domain/use_cases/fetch_my_order_delivery_uc.dart';
import '../../../on_boarding/domain/use_cases/get_setting_data_uc.dart';
import '../../domain/entities/branch_entity.dart';
import '../../domain/entities/process_order_entity.dart';
import '../../domain/use_cases/fetch_manager_orders_uc.dart';
import '../../domain/use_cases/fetch_owner_branches_uc.dart';
import '../../domain/use_cases/fetch_owner_orders_uc.dart';
import '../pages/delivery_track_map_screen.dart';

part 'home_state.dart';

class HomeCubit extends Cubit<HomeState> {
  final GetProductsUseCase getProductsUseCase;
  final GetUserAddressesUseCase getUserAddressesUseCase;
  final GetSettingsUseCase getSettingsUseCase;
  final FetchProcessingOrdersUseCase fetchProcessingOrdersUseCase;
  final UpdateOrderStatusUseCase updateOrderStatusUseCase;
  final FetchOwnerOrdersUseCase fetchOwnerOrdersUseCase;
  final FetchOwnerBranchesUseCase fetchOwnerBranchesUseCase;
  final FetchManagerOrdersUseCase fetchManagerOrdersUseCase;
  final FetchMyDeliveryOrdersUseCase fetchMyDeliveryOrdersUseCase;

  HomeCubit({
    required this.getProductsUseCase,
    required this.getUserAddressesUseCase,
    required this.getSettingsUseCase,
    required this.updateOrderStatusUseCase,
    required this.fetchProcessingOrdersUseCase,
    required this.fetchOwnerOrdersUseCase,
    required this.fetchOwnerBranchesUseCase,
    required this.fetchManagerOrdersUseCase,
    required this.fetchMyDeliveryOrdersUseCase,
  }) : super(HomeInitial());

  final CartDatabaseService cartDatabase = getIt<CartDatabaseService>();

  List<CategoryWithProductsEntity> allProducts = [];
  List<UserAddressEntity> userAddresses = [];

  Map<String, bool> addedToCart = {};
  bool isOrderAllowed = true;

  Future<void> fetchProducts() async {
    emit(HomeLoading());

    try {
      final products = await getProductsUseCase.call();
      allProducts = products;

      await _checkCartForProducts(products);

      emit(HomeLoaded(products));
    } catch (e) {
      emit(HomeError(e.toString()));
    }
  }

  Future<void> _checkCartForProducts(
      List<CategoryWithProductsEntity> products) async {
    final cartProducts = await cartDatabase.getAllCartProducts();

    for (var category in products) {
      for (var product in category.products) {
        final isInCart = cartProducts.any((cartProduct) =>
        cartProduct.id == product.id);
        addedToCart[product.id.toString()] = isInCart;
      }
    }
  }

  Future<void> toggleAddToCart(ProductEntity product,
      BuildContext context) async {
    final productId = product.id.toString();

    if (!isOrderAllowed) {
      showTimeRestrictionDialog(context);
      return;
    }

    final isInCart = addedToCart[productId] ?? false;
    addedToCart[productId] = !isInCart;

    if (!isInCart) {
      await cartDatabase.insertProduct(product);
    } else {
      await cartDatabase.deleteProduct(product.id);
    }

    emit(HomeProductUpdated());
  }

  Future<void> checkOrderTime() async {
    isOrderAllowed = await canPlaceOrder();
    emit(HomeLoaded([]));
  }

  String? dayStart;
  String? dayEnd;
  late DateTime startTime;
  late DateTime endTime;

  Future<bool> canPlaceOrder() async {
    try {
      // Fetch dayStart and dayEnd from cache
      dayStart =
      await getIt<CacheHelper>().getData(key: AppLocalCacheKey.dayStart);
      dayEnd = await getIt<CacheHelper>().getData(key: AppLocalCacheKey.dayEnd);

      if (dayStart == null || dayEnd == null) {
        log(
            " dayStart or dayEnd is null: dayStart=$dayStart, dayEnd=$dayEnd");
        return false;
      }

      final now = DateTime.now();
      startTime = _combineDateAndTime(now, dayStart!);
      final endTimeRaw = _combineDateAndTime(now, dayEnd!);

      endTime = endTimeRaw.isBefore(startTime)
          ? endTimeRaw.add(Duration(days: 1))
          : endTimeRaw;

      log(" now: $now");
      log(" startTime: $startTime");
      log(" endTime: $endTime");

      final allowed = now.isAfter(startTime) && now.isBefore(endTime);
      log(" isOrderAllowed: $allowed");
      return allowed;
    } catch (e) {
      log(" Error checking order time: $e");
      return false;
    }
  }
  List<OrderDetailsEntity> ownerOrders = [];

  Future<void> fetchOwnerOrders({
    required int branchId,
    required List<String> status,
  }) async {
    emit(HomeLoading());
    try {
      final orders = await fetchOwnerOrdersUseCase(
        branchId: branchId,
        status: status,
      );

      ownerOrders = orders;
      emit(HomeLoaded([]));
    } catch (e) {
      emit(HomeError('Failed to fetch owner orders: $e'));
    }
  }

  // Helper function to combine date and time
  DateTime _combineDateAndTime(DateTime date, String timeString) {
    final timeParts = timeString.split(':');
    final hours = int.parse(timeParts[0]);
    final minutes = int.parse(timeParts[1]);
    return DateTime(date.year, date.month, date.day, hours, minutes);
  }


  void showTimeRestrictionDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return const TimeRestrictionDialog();
      },
    );
  }


  Future<void> fetchUserAddresses(BuildContext context) async {
    try {
      final addresses = await getUserAddressesUseCase.execute();
      userAddresses = addresses;

      if (userAddresses.isEmpty) {
        showNoAddressesBottomSheet(context);
      }
      emit(HomeLoaded([]));
    } catch (e) {
      emit(HomeError('Failed to fetch addresses: $e'));
    }
  }

  void showNoAddressesBottomSheet(BuildContext context) {
    showModalBottomSheet(
      backgroundColor: AppColors.white,
      context: context,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(16.r),
        ),
      ),
      builder: (BuildContext context) {
        return AddNewAddressBottomSheet(userAddresses: userAddresses,);
      },
    );
  }

  SettingsEntity? settingsEntity;

  Future<void> fetchSettings() async {
    try {
      // Emit loading state while fetching the settings
      emit(HomeLoading());

      // Fetch settings entity using the use case
      settingsEntity = await getSettingsUseCase();

      if (settingsEntity != null) {
        // Log successful settings fetch
        log('[OnBoarding] Settings fetched: Banner Image - ${settingsEntity!
            .bannerImage}');
        log(
            '[OnBoarding] Settings fetched: Product List Text (EN) - ${settingsEntity!
                .productListTextEn}');

        // Save the settings in local cache
        await _saveSettingsToCache(settingsEntity!);

        // Emit HomeLoaded state with an empty list (as per your original code)
        emit(HomeLoaded([]));

        // Check if orders can be placed based on the fetched settings
        // await checkOrderTime();
      } else {
        // Log and emit error state if settings are null
        log('[OnBoarding] Settings data is null');
        emit(HomeError('Settings data is null'));
      }
    } catch (error, stackTrace) {
      // Log error and stack trace in case of failure
      log(
          '[OnBoarding] Failed to fetch settings data: $error\nStackTrace: $stackTrace');
      emit(HomeError(error.toString()));
    }
  }

// Method to save settings in cache
  Future<void> _saveSettingsToCache(SettingsEntity settings) async {
    try {
      await getIt<CacheHelper>().saveData(
          key: AppLocalCacheKey.dayStart, val: settings.dayStart);
      await getIt<CacheHelper>().saveData(
          key: AppLocalCacheKey.dayEnd, val: settings.dayEnd);
      await getIt<CacheHelper>().saveData(
          key: AppLocalCacheKey.minimumOrder, val: settings.minimumOrder);
      log('[OnBoarding] Settings saved to cache successfully');
    } catch (error) {
      log('[OnBoarding] Error saving settings to cache: $error');
    }
  }

  Future<void> checkRoleAndNavigate(BuildContext context) async {
    // Fetch the role from cache
    String? role = await getIt<CacheHelper>().getData(key: AppLocalCacheKey.role);

    print("Fetched role: $role");

    if (role == 'client') {
      print("Role is 'client', clearing data and showing toast.");

      await getIt<CacheHelper>().removeData(key: AppLocalCacheKey.role);
      await getIt<CacheHelper>().removeData(key: AppLocalCacheKey.token);
      await getIt<CacheHelper>().removeData(key: AppLocalCacheKey.userId);

       Fluttertoast.showToast(
        msg: "This app is for delivery or manager only.",
        toastLength: Toast.LENGTH_LONG,
        gravity: ToastGravity.BOTTOM,
        backgroundColor: Colors.red,
        textColor: Colors.white,
        fontSize: 16.0,
      );

         Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (context) => OnBoardingScreen()),
              (route) => false,
        );
      } else {
        print("Context is no longer valid.");
      }

  }
  List<OrderDetailsEntity> processingOrders = [];

  // Future<void> fetchProcessingOrders() async {
  //   emit(HomeLoading());
  //   try {
  //     // Call the use case to fetch processing orders
  //     final orders = await fetchProcessingOrdersUseCase.call();
  //     processingOrders = orders;
  //
  //     emit(HomeLoaded([])); // Emit loaded state, or update with the orders if needed
  //   } catch (e) {
  //     emit(HomeError('Failed to fetch processing orders: $e'));
  //   }
  // }

  Future<void> updateOrderStatusToShipped({
    required int orderId,
    required double orderLatitude,
    required double orderLongitude,
    required OrderDetailsEntity order,
    required BuildContext context,
  }) async {
    emit(HomeLoading());

    try {
      // —— Debug: print full order snapshot BEFORE we do anything
      _debugPrintOrder(order, tag: 'BEFORE_SHIP');

       final ready = await ensureLocationReady(context);
      if (!ready) {
        emit(HomeError('Location not granted/enabled'));
        return;
      }

      // 2) Update on server
      await updateOrderStatusUseCase.execute(orderId);


      Fluttertoast.showToast(
        msg: LocaleKeys.orderStartedShipping.tr(),
        toastLength: Toast.LENGTH_SHORT,
        gravity: ToastGravity.BOTTOM,
        backgroundColor: Colors.green,
        textColor: Colors.white,
        fontSize: 14.0,
      );

      Navigator.of(context).push(

        MaterialPageRoute(
          builder: (_) => DeliveryTrackScreen(order: order ,showBanner: false,),
        ),
      );

      emit(OrderStatusUpdated());
    } catch (e) {
      Fluttertoast.showToast(
        msg: e.toString(),
        toastLength: Toast.LENGTH_SHORT,
        gravity: ToastGravity.BOTTOM,
        backgroundColor: Colors.red,
        textColor: Colors.white,
        fontSize: 14.0,
      );
      emit(HomeError('$e'));
      fetchOrdersAccordingToRole(myOrdersOnly: true);
    }
  }

  /// Pretty printer for OrderDetailsEntity (focus on delivery, but shows key bits)
  void _debugPrintOrder(OrderDetailsEntity o, {String tag = 'ORDER'}) {
    final client = o.client;
    final addr = o.address;
    final del = o.delivery;
    final delUser = del?.user;
    final delBranch = del?.branch;

    final buf = StringBuffer()
      ..writeln('[$tag] ─────────────────────────────────────────')
      ..writeln('id=${o.id}  status=${o.status}  createdAt=${o.createdAt}')
      ..writeln('subtotal=${o.subtotal}  shipping=${o.shipping}  total=${o.total}')
      ..writeln('time=${o.time}  shippedAt=${o.shippedAt}  completedAt=${o.completedAt}')
      ..writeln('— CLIENT —')
      ..writeln('  id=${client?.id}  name=${client?.name}  phone=${client?.phone}  email=${client?.email}')
      ..writeln('— ADDRESS —')
      ..writeln('  full=${addr?.fullAddress}')
      ..writeln('  building=${addr?.buildingNumber}  floor=${addr?.floor}  apt=${addr?.apartmentNumber}')
      ..writeln('  lat=${addr?.lat}  long=${addr?.long}')
      ..writeln('  streetId=${addr?.street?.id}  streetName=${addr?.street?.name}')
      ..writeln('  area=${addr?.street?.area?.name}  city=${addr?.street?.area?.city?.name}')
      ..writeln('— DELIVERY —')
      ..writeln('  deliveryId=${del?.id}')
      ..writeln('  user: id=${delUser?.id}  name=${delUser?.name}  phone=${delUser?.phone}  email=${delUser?.email}')
      ..writeln('  branch: id=${delBranch?.id}  name=${delBranch?.name}')
      ..writeln('— PRODUCTS (${o.products?.length ?? 0}) —');

    final products = o.products ?? const <AllProductEntity>[];
    for (var i = 0; i < products.length; i++) {
      final p = products[i];
      buf.writeln(
          '  #$i id=${p.id} name=${p.name} qty=${p.quantity} price=${p.price} total=${p.total}');
    }

    buf.writeln('[$tag] ─────────────────────────────────────────');
    log(buf.toString());
  }

  Future<bool> ensureLocationReady(BuildContext context) async {
    // A) Services ON?
    if (!await Geolocator.isLocationServiceEnabled()) {
      final enable = await _askEnableLocationServices(context);
      if (enable != true) return false;

      await Geolocator.openLocationSettings();
      await Future.delayed(const Duration(milliseconds: 800));

      if (!await Geolocator.isLocationServiceEnabled()) {
        _toast(context, LocaleKeys.locationServiceDisabled.tr());
        return false;
      }
    }

    // B) Permission OK?
    LocationPermission perm = await Geolocator.checkPermission();

    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }

    if (perm == LocationPermission.denied) {
      _toast(context, LocaleKeys.locationPermissionDenied.tr());
      return false;
    }

    if (perm == LocationPermission.deniedForever) {
      final open = await _askOpenAppSettings(context);
      if (open != true) return false;

      await Geolocator.openAppSettings();
      await Future.delayed(const Duration(milliseconds: 800));

      perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.deniedForever || perm == LocationPermission.denied) {
        _toast(context, LocaleKeys.locationPermissionPermanentlyDenied.tr());
        return false;
      }
    }

    return true;
  }
  Future<bool?> _askEnableLocationServices(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        backgroundColor: cs.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              width: 36, height: 36,
              decoration: BoxDecoration(color: AppColors.mainColor.withOpacity(0.12), shape: BoxShape.circle),
              child: Icon(Icons.location_disabled_rounded, color: AppColors.mainColor),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(LocaleKeys.error.tr(), style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
          ],
        ),
        content: Text(
          LocaleKeys.locationServiceDisabled.tr(),
          style: theme.textTheme.bodyMedium?.copyWith(height: 1.35),
        ),
           actions: [
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 48, // same height for both
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        side: BorderSide(color: Theme.of(context).primaryColor, width: 1.5),
                        foregroundColor: Theme.of(context).primaryColor,
                        backgroundColor: Colors.transparent,
                      ),
                      onPressed: () => Navigator.pop(context, false),
                      child: Text(LocaleKeys.cancel.tr()),
                    ),
                  ),
                ),
                const SizedBox(width: 12), // space between buttons
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        backgroundColor: Theme.of(context).primaryColor,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () => Navigator.pop(context, true),
                      child: Text(LocaleKeys.ok.tr()),
                    ),
                  ),
                ),
              ],
            ),
          ],



      ),
    );
  }

  Future<bool?> _askOpenAppSettings(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        backgroundColor: cs.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              width: 36, height: 36,
              decoration: BoxDecoration(color: cs.primary.withOpacity(0.12), shape: BoxShape.circle),
              child: Icon(Icons.lock_outline, color: cs.primary),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(LocaleKeys.error.tr(), style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              LocaleKeys.locationPermissionPermanentlyDenied.tr(),
              style: theme.textTheme.bodyMedium?.copyWith(height: 1.35),
            ),
            const SizedBox(height: 12),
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
                      style: theme.textTheme.bodySmall?.copyWith(color: cs.onSecondaryContainer),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(LocaleKeys.cancel.tr()),
          ),
          ElevatedButton(
            onPressed: () async {
              await Geolocator.openAppSettings();
              if (context.mounted) Navigator.pop(context, true);
            },
            child: Text(LocaleKeys.ok.tr()),
          ),
        ],
      ),
    );
  }

  void _toast(BuildContext context, String msg) {
    Fluttertoast.showToast(
      msg: msg,
      toastLength: Toast.LENGTH_SHORT,
      gravity: ToastGravity.BOTTOM,
      backgroundColor: Colors.red,
      textColor: Colors.white,
      fontSize: 14.0,
    );
  }

  List<BranchOwnerEntity> ownerBranches = [];

  Future<void> fetchOwnerBranches() async {
    emit(HomeLoading());
    try {
      final branches = await fetchOwnerBranchesUseCase();

      ownerBranches = branches;

       emit(HomeBranchesLoaded(branches));
    } catch (e) {
      emit(HomeError('Failed to fetch owner branches: $e'));
    }
  }

  BranchOwnerEntity? selectedBranch;

  void setSelectedBranch(BranchOwnerEntity branch) async {
    selectedBranch = branch;
    emit(HomeLoading());
    try {
      // Fetch processing orders for home screen
      processingOrders = await fetchOwnerOrdersUseCase(
        branchId: branch.id,
        status: ['processing', 'shipped'],
      );
      // Also fetch completed orders for my orders screen
      ownerOrders = await fetchOwnerOrdersUseCase(
        branchId: branch.id,
        status: ['completed'],
      );
      emit(HomeLoaded([]));
      emit(HomeOrdersLoaded(processingOrders));
    } catch (e) {
      emit(HomeError('Failed to fetch orders: $e'));
    }
  }

  List<OrderDetailsEntity> managerOrders = [];

  Future<void> fetchManagerOrders() async {
    emit(HomeLoading());
    try {
      final orders = await fetchManagerOrdersUseCase(
        status: ['processing', 'shipped'],
      );
      managerOrders = orders;
      emit(HomeLoaded([]));
    } catch (e) {
      emit(HomeError('Failed to fetch manager orders: $e'));
    }
  }
  Future<void> fetchOrdersAccordingToRole({bool myOrdersOnly = false}) async {
    emit(HomeLoading());

    try {
      final role = await getIt<CacheHelper>().getData(key: AppLocalCacheKey.role);
      log(' Current role: $role');

      final statuses = myOrdersOnly ? ['completed'] : ['processing', 'shipped'];

      if (role == 'owner') {
        // Use selectedBranch if available, otherwise fetch branches and use first
        if (selectedBranch != null) {
          final orders = await fetchOwnerOrdersUseCase(
            branchId: selectedBranch!.id,
            status: statuses,
          );
          ownerOrders = orders;
        } else {
          final branches = await fetchOwnerBranchesUseCase();
          if (branches.isNotEmpty) {
            final branchId = branches.first.id;
            final orders = await fetchOwnerOrdersUseCase(
              branchId: branchId,
              status: statuses,
            );
            ownerOrders = orders;
          } else {
            emit(HomeError('No branches found for owner.'));
            return;
          }
        }
      } else if (role == 'manager') {
        final orders = await fetchManagerOrdersUseCase(
          status: statuses,
        );
        managerOrders = orders;
      } else if (role == 'delivery') {
        if (myOrdersOnly == true) {
          final orders = await fetchMyDeliveryOrdersUseCase.execute();
          processingOrders = orders;
        } else {
          final orders = await fetchProcessingOrdersUseCase();
          processingOrders = orders;
        }
      }
      else {
        emit(HomeError(' $role'));
        return;
      }

      emit(HomeLoaded([]));
    } catch (e, stack) {
      log(' $e\n$stack');
      emit(HomeError('Failed to fetch orders: $e'));
    }
  }

}