import 'package:bakeDelivary/features/home/presentation/widgets/order_details_widget.dart';
import 'package:bakeDelivary/features/home_layout/presentation/manager/home_layout_cubit.dart';
import 'package:bakeDelivary/features/home_layout/presentation/pages/home_layout.dart';
import 'package:bakeDelivary/features/my_orders/presentation/widgets/order_placed_section_delivery.dart';
import 'package:bakeDelivary/features/order_details/presentation/widgets/order_details_summary.dart';
import 'package:bakeDelivary/features/profile/presentation/manager/profile_cubit.dart';
import 'package:bakeDelivary/shared_widgets/buttons/elevated_btn_widget.dart';
import 'package:bakeDelivary/shared_widgets/custom_app_bar/custom_app_bar.dart';
import 'package:bakeDelivary/core/utils/app_colors.dart';
import 'package:bakeDelivary/features/my_orders/presentation/manager/my_orders_cubit.dart';
import 'package:bakeDelivary/features/home/domain/entities/process_order_entity.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:bakeDelivary/generated/locale_keys.g.dart';
import 'package:bakeDelivary/config/routes/app_routes.dart';

import '../../../../core/app_constants/local_cache_keys.dart';
import '../../../../core/helpers/shared_prefrences.dart';
import '../../../../injection_container.dart';
import '../../../home/domain/entities/all_product_entity.dart';
import '../../../home/presentation/manager/home_cubit.dart';
import '../../../home/presentation/pages/manager_track_delivery_screen.dart';

class MyOrderDetailsDeliveryScreen extends StatelessWidget {
  const MyOrderDetailsDeliveryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final orderDetails = ModalRoute.of(context)?.settings.arguments as OrderDetailsEntity;
    final orderId = orderDetails.id ?? 0;
     final fullAddress = "${orderDetails.address?.fullAddress ?? ''}, "
        "${orderDetails.address?.street?.name ?? ''}, "
        "${LocaleKeys.building.tr()} ${orderDetails.address?.buildingNumber ?? ''}, "
        "${LocaleKeys.floor.tr()} ${orderDetails.address?.floor ?? ''}, "
        "${LocaleKeys.apartment.tr()} ${orderDetails.address?.apartmentNumber ?? ''}";

    final latitude = double.tryParse(orderDetails.address?.lat ?? '') ?? 0.0;
    final longitude = double.tryParse(orderDetails.address?.long ?? '') ?? 0.0;

    return WillPopScope(
      onWillPop: () async {
        final homeCubit = getIt<HomeCubit>();
        // homeCubit.fetchOrdersAccordingToRole();
        homeCubit.checkRoleAndNavigate(context);

        // Load profile
        getIt<ProfileCubit>().loadProfile();
        
        // Navigate to My Orders tab in navigation bar (index 1)
        getIt<HomeLayoutCubit>().changeTab(0);
        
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
            final homeCubit = getIt<HomeCubit>();
            // homeCubit.fetchOrdersAccordingToRole();
            homeCubit.checkRoleAndNavigate(context);

            // Load profile
            getIt<ProfileCubit>().loadProfile();
            
            // Navigate to My Orders tab in navigation bar (index 1)
            getIt<HomeLayoutCubit>().changeTab(0);
            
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
                latitude: latitude,
                longitude: longitude,
                deliveryDetails: orderDetails.delivery?.user?.name ?? '',
                customerName: orderDetails.client?.name ?? '',
                phoneNumber: orderDetails.client?.phone ?? '',
                address: fullAddress,
                street: orderDetails.address?.street?.name ?? '',
                building: orderDetails.address?.buildingNumber ?? '',
                floor: orderDetails.address?.floor ?? '',
                apartment: orderDetails.address?.apartmentNumber ?? '',
                orderId: orderId,
              ),
              SizedBox(height: 16.h),
              OrdersPlacedSectionDelivery(orderDetails: orderDetails),
              SizedBox(height: 20.h),
              OrderDetailsSummary(
                productCost: orderDetails.subtotal ?? 0.0,
                deliveryCost: orderDetails.shipping ?? 0.0,
              ),
              SizedBox(height: 25.h),
              BlocBuilder<HomeCubit, HomeState>(
                builder: (context, state) {
                  final cachedRole = getIt<CacheHelper>().getData(key: AppLocalCacheKey.role);

                  // ✅ CASE: Order is Completed
                  if (orderDetails.status == 'completed') {
                    return Container(
                      width: double.infinity,
                      padding: EdgeInsets.all(16),
                      margin: EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: Colors.green.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.green.shade200),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.check_circle_outline, color: Colors.green, size: 28),
                          SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              LocaleKeys.order_delivered_message.tr(),
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: Colors.green.shade800,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }

                  // ✅ CASE: Order is Shipped
                  if (orderDetails.status == 'shipped') {
                    if (cachedRole == 'delivery') {
                      return Center(
                        child: CustomElevatedButtonWidget(
                          btnWidth: 200.w,
                          btnHeight: 50.h,
                          text: LocaleKeys.delivered.tr(),
                          onPressed: () {
                            context.read<MyOrdersCubit>().completeOrder(orderDetails.id ?? 0, context);
                          },
                          textStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: AppColors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 16.sp,
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.completeColor,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(30),
                            ),
                          ),
                        ),
                      );
                    } else {
                      return Column(
                        children: [
                          orderDetails.status == 'processing' && cachedRole != 'delivery' ? Container(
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
                          ) : SizedBox(),
                          SizedBox(height: 25.h),
                          Builder(
                            builder: (context) {
                              final currentUserId = getIt<CacheHelper>().getData(key: AppLocalCacheKey.userId) as int?;
                              final assignedDeliveryId = orderDetails.delivery?.user?.id;
                              
                              // Check if current user is a delivery person trying to access order assigned to another
                              final isDeliveryTryingToAccessOtherOrder = cachedRole == 'delivery' &&
                                                                          assignedDeliveryId != null &&
                                                                          currentUserId != null &&
                                                                          assignedDeliveryId != currentUserId;
                              
                              if (isDeliveryTryingToAccessOtherOrder) {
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
                              
                              return Center(
                                child: CustomElevatedButtonWidget(
                                  btnWidth: 200.w,
                                  btnHeight: 50.h,
                                  text: LocaleKeys.open_map.tr(),
                                  onPressed: () {
                                    final latitude = double.tryParse(orderDetails.address?.lat ?? '') ?? 0.0;
                                    final longitude = double.tryParse(orderDetails.address?.long ?? '') ?? 0.0;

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
                              );
                            },
                          ),
                        ],
                      );
                    }
                  }

                   if (orderDetails.status == 'processing' && cachedRole != 'delivery') {
                    return Container(
                      width: double.infinity,
                      padding: EdgeInsets.all(16),
                      margin: EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: Colors.orange.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.orange.shade200),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.info_outline, color: Colors.orange, size: 28),
                          SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              LocaleKeys.not_assigned_message.tr(),
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: Colors.orange.shade800,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }

                   return const SizedBox();
                },
              ),

            ],
          ),
        ),
      ),
    );
  }
}
