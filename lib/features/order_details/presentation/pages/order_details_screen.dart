import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:bakeDelivary/core/utils/app_colors.dart';
import 'package:bakeDelivary/features/cart/presentation/manager/cart_cubit.dart';
import 'package:bakeDelivary/features/order_details/presentation/manager/order_details_cubit.dart';
import 'package:bakeDelivary/features/home/presentation/manager/home_cubit.dart';
import 'package:bakeDelivary/injection_container.dart';
import 'package:bakeDelivary/shared_widgets/custom_app_bar/custom_app_bar.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:bakeDelivary/generated/locale_keys.g.dart';

import '../widgets/order_address_delivery_details.dart';
import '../widgets/orders_placed_details.dart';
import '../widgets/order_details_summary.dart';
import '../widgets/order_tracking_details.dart';

class OrderDetailsScreen extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final orderDetails = getIt<CartCubit>().currentOrder;

    String fullAddress = "${orderDetails?.address.fullAddress}, "
        "${orderDetails?.address.street.name}, "
        "${LocaleKeys.building.tr()} ${orderDetails?.address.buildingNumber}, "
        "${LocaleKeys.floor.tr()} ${orderDetails?.address.floor}, "
        "${LocaleKeys.apartment.tr()} ${orderDetails?.address.apartmentNumber}";

    return Scaffold(
      appBar: CustomAppBar(
        title: LocaleKeys.orderDetailsTitle.tr(),
        onBackPressed: () {
          Navigator.pop(context);
        },
      ),
      body: orderDetails == null
          ? Center(child: CircularProgressIndicator(color: AppColors.mainColor))
          : BlocBuilder<HomeCubit, HomeState>(
              builder: (context, state) {
                // Try to find the order in HomeCubit's orders list to get delivery info
                String? deliveryPersonName;
                
                if (state is HomeOrdersLoaded) {
                  final orders = state.orders;
                  try {
                    final foundOrder = orders.firstWhere(
                      (order) => order.id == orderDetails.id,
                    );
                    deliveryPersonName = foundOrder.delivery?.user?.name;
                  } catch (e) {
                    // Order not found in the list, deliveryPersonName stays null
                  }
                }

                return SingleChildScrollView(
                  padding: EdgeInsets.all(16.w),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      OrderTrackingDetails(orderId: orderDetails.id.toString()),
                      SizedBox(height: 16.h),
                      Divider(
                        color: AppColors.stroke,
                        thickness: 0.5,
                      ),
                      SizedBox(height: 16.h),
                      AddressAndDeliveryDetails(
                        lat: double.parse(orderDetails.address.lat),
                        lng: double.parse(orderDetails.address.long),
                        address: fullAddress,
                        phoneNumber: orderDetails.client.phone,
                        orderId: orderDetails.id,
                        deliveryDetails: deliveryPersonName ?? '',
                      ),

                      SizedBox(height: 16.h),
                      // OrdersPlacedSection(orderDetails: orderDetails),
                      SizedBox(height: 20.h),
                      OrderDetailsSummary(
                        productCost: orderDetails.subtotal,
                        deliveryCost: orderDetails.shipping,
                      ),
                      SizedBox(height: 25.h),
                    ],
                  ),
                );
              },
            ),
    );
  }
}
