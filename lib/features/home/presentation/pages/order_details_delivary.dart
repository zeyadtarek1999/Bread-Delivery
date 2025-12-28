import 'package:bakeDelivary/features/home/presentation/manager/home_cubit.dart';
import 'package:bakeDelivary/features/order_details/presentation/widgets/order_details_summary.dart';
import 'package:bakeDelivary/features/order_details/presentation/widgets/orders_placed_details.dart';
import 'package:bakeDelivary/generated/locale_keys.g.dart';
import 'package:bakeDelivary/injection_container.dart';
import 'package:bakeDelivary/shared_widgets/buttons/elevated_btn_widget.dart';
import 'package:bakeDelivary/shared_widgets/custom_app_bar/custom_app_bar.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:bakeDelivary/core/utils/app_colors.dart';
import 'package:bakeDelivary/features/profile/presentation/manager/profile_cubit.dart';
import 'package:bakeDelivary/features/home_layout/presentation/manager/home_layout_cubit.dart';

import '../../../../config/routes/app_routes.dart';
import '../../../../core/app_constants/local_cache_keys.dart';
import '../../../../core/helpers/shared_prefrences.dart';
import '../../../my_orders/presentation/manager/my_orders_cubit.dart';
import '../../domain/entities/all_product_entity.dart';
import '../widgets/order_details_widget.dart';
import 'delivery_track_map_screen.dart';
import 'manager_track_delivery_screen.dart';

class OrderDetailsDelivary extends StatelessWidget {
  const OrderDetailsDelivary({super.key});

  @override
  Widget build(BuildContext context) {
    final cachedRole = getIt<CacheHelper>().getData(key: AppLocalCacheKey.role);
    final orderId = ModalRoute.of(context)?.settings.arguments as int;
    final processingOrders = cachedRole == 'owner'
        ? context.read<HomeCubit>().processingOrders
        : cachedRole == 'manager'
        ? context.read<HomeCubit>().managerOrders
        : context.read<HomeCubit>().processingOrders;

    final OrderDetailsEntity orderDetails =
    processingOrders.firstWhere((order) => order.id == orderId);

    final address = orderDetails.address;
    final client = orderDetails.client;

    return WillPopScope(
      onWillPop: () async {
        // Navigate to Orders tab in navigation bar (index 0)
        getIt<HomeLayoutCubit>().goToHome();
        
        // Pop back to HomeLayout level
        Navigator.popUntil(context, (route) => 
          route.settings.name == AppRoutes.homeLayout || 
          route.isFirst
        );

        return false;
      },
      child: Scaffold(
        appBar: CustomAppBar(
          title: LocaleKeys.orderDetailsTitle.tr(),
          onBackPressed: () {
            // Navigate to Orders tab in navigation bar (index 0)
            getIt<HomeLayoutCubit>().goToHome();

            // Pop back to HomeLayout level
            Navigator.popUntil(context, (route) =>
              route.settings.name == AppRoutes.homeLayout ||
              route.isFirst
            );
          },
        ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(16.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            OrderDetailsWidget(
              latitude: double.tryParse(address!.lat ?? '') ?? 0.0,
              longitude: double.tryParse(address.long ?? '') ?? 0.0,
              deliveryDetails: orderDetails.delivery?.user?.name ?? '',
              customerName: client?.name ?? '',
              phoneNumber: client?.phone ?? '',
              address: address.fullAddress ?? '',
              street: address.street?.name ?? '',
              building: address.buildingNumber ?? '',
              floor: address.floor ?? '',
              apartment: address.apartmentNumber ?? '',
              orderId: orderId,
            ),
            SizedBox(height: 16.h),
            OrdersPlacedSection(orderDetails: orderDetails),
            SizedBox(height: 20.h),
            OrderDetailsSummary(
              productCost: orderDetails.subtotal ?? 0.0,
              deliveryCost: orderDetails.shipping ?? 0.0,
            ),
            SizedBox(height: 25.h),

             if (orderDetails.status == 'processing' && cachedRole == 'delivery')
              Center(
                child: CustomElevatedButtonWidget(
                  btnWidth: 200.w,
                  btnHeight: 50.h,
                  text: LocaleKeys.start_delivery.tr(),
                  onPressed: () {
                    final latitude = double.tryParse(address.lat ?? '') ?? 0.0;
                    final longitude = double.tryParse(address.long ?? '') ?? 0.0;
                    context.read<HomeCubit>().updateOrderStatusToShipped(
                      order: orderDetails,
                      orderId: orderId,
                      orderLatitude: latitude,
                      orderLongitude: longitude,
                      context: context,
                    );
                  },
                  textStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppColors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 16.sp,
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).primaryColor,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                  ),
                ),
              )

             else if (cachedRole == 'delivery')
               Builder(
                 builder: (context) {
                   final currentUserId = getIt<CacheHelper>().getData(key: AppLocalCacheKey.userId) as int?;
                   final assignedDeliveryId = orderDetails.delivery?.user?.id;
                   
                   // Check if order is assigned to another delivery person
                   final isAssignedToAnother = assignedDeliveryId != null && 
                                               currentUserId != null && 
                                               assignedDeliveryId != currentUserId;
                   
                   if (isAssignedToAnother) {
                     return Container(
                       width: double.infinity,
                       padding: EdgeInsets.all(16),
                       margin: EdgeInsets.symmetric(vertical: 12),
                       decoration: BoxDecoration(
                         color: Colors.red.withOpacity(0.1),
                         borderRadius: BorderRadius.circular(16),
                         border: Border.all(color: Colors.red.shade200),
                       ),
                       child: Row(
                         crossAxisAlignment: CrossAxisAlignment.start,
                         children: [
                           Icon(Icons.error_outline, color: Colors.red, size: 28),
                           SizedBox(width: 12),
                           Expanded(
                             child: Text(
                               LocaleKeys.order_assigned_to_another_delivery.tr(),
                               style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                 color: Colors.red.shade800,
                                 fontWeight: FontWeight.w600,
                                 fontSize: 14.sp,
                               ),
                             ),
                           ),
                         ],
                       ),
                     );
                   }
                   
                   return Column(
                     children: [
                        Center(
                         child: CustomElevatedButtonWidget(
                           btnWidth: 200.w,
                           btnHeight: 50.h,
                           text: LocaleKeys.end_delivery.tr(),
                           onPressed: () {
                             context.read<MyOrdersCubit>().completeOrder(orderId, context);
                           },
                           textStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(
                             color: AppColors.white,
                             fontWeight: FontWeight.w600,
                             fontSize: 16.sp,
                           ),
                           style: ElevatedButton.styleFrom(
                             backgroundColor: Theme.of(context).primaryColor,
                             shape: RoundedRectangleBorder(
                               borderRadius: BorderRadius.circular(30),
                             ),
                           ),
                         ),
                       ),

                       SizedBox(height: 16.h),

                       Center(
                         child: CustomElevatedButtonWidget(
                           btnWidth: 200.w,
                           btnHeight: 50.h,
                           text: LocaleKeys.continue_delivery.tr(),
                           onPressed: () async {
                             final ready = await context.read<HomeCubit>().ensureLocationReady(context);
                             if (!ready) return;

                             Navigator.of(context).push(
                               MaterialPageRoute(
                                 builder: (_) => DeliveryTrackScreen(
                                   order: orderDetails,
                                 ),
                               ),
                             );
                           },
                           textStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(
                             color: AppColors.white,
                             fontWeight: FontWeight.w600,
                             fontSize: 16.sp,
                           ),
                           style: ElevatedButton.styleFrom(
                             backgroundColor: Colors.orange, // different color for distinction
                             shape: RoundedRectangleBorder(
                               borderRadius: BorderRadius.circular(30),
                             ),
                           ),
                         ),
                       ),

 
                     ],
                   );
                 },
               )
,

            if (orderDetails.status == 'processing' && cachedRole != 'delivery') ...[
              SizedBox(height: 25.h),
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(16),
                margin: EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.orange.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.orange.shade200),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.access_time_filled, color: Colors.orange, size: 28),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        LocaleKeys.order_processing_message.tr(),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Colors.orange.shade800,
                          fontWeight: FontWeight.w600,
                          fontSize: 14.sp,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // Show "Open Map" button only for non-delivery roles when order is shipped
            if (orderDetails.status == 'shipped' && cachedRole != 'delivery') ...[
              SizedBox(height: 25.h),
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(16),
                margin: EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 10,
                      offset: Offset(0, 4),
                    ),
                  ],
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.local_shipping_outlined,
                      color: Theme.of(context).primaryColor,
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        LocaleKeys.delivery_in_progress_message.tr(),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 25.h),
              Center(
                child: CustomElevatedButtonWidget(
                  btnWidth: 200.w,
                  btnHeight: 50.h,
                  text: LocaleKeys.open_map.tr(),
                  onPressed: () async {
                    final ready = await context.read<HomeCubit>().ensureLocationReady(context);
                    if (!ready) return;

                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ManagerTrackDeliveryScreen(order: orderDetails),
                      ),
                    );
                  },
                  textStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppColors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 16.sp,
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).primaryColor,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
      ),
    );
  }
}
