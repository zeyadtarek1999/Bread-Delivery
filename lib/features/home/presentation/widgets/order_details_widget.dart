import 'package:bakeDelivary/core/utils/app_colors.dart';
import 'package:bakeDelivary/gen/assets.gen.dart';
import 'package:bakeDelivary/generated/locale_keys.g.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../order_details/presentation/pages/show_in_map_screen.dart';

class OrderDetailsWidget extends StatelessWidget {
  final String customerName;
  final String deliveryDetails;
  final String phoneNumber;
  final int orderId;
  final String address;
  final String street;
  final String building;
  final String floor;
  final String apartment;
  final double latitude;
  final double longitude;

  const OrderDetailsWidget({
    Key? key,
    required this.customerName,
    required this.orderId,
    required this.deliveryDetails,
    required this.phoneNumber,
    required this.address,
    required this.street,
    required this.building,
    required this.floor,
    required this.apartment,
    required this.latitude,
    required this.longitude,
  }) : super(key: key);

  Future<void> _makePhoneCall(String phoneNumber) async {
    final Uri phoneUri = Uri(scheme: 'tel', path: phoneNumber.replaceAll(' ', ''));

    var status = await Permission.phone.status;
    if (!status.isGranted) {
      status = await Permission.phone.request();
    }

    if (status.isGranted && await canLaunchUrl(phoneUri)) {
      await launchUrl(phoneUri, mode: LaunchMode.externalApplication);
    } else {
      debugPrint("❌ Cannot launch phone dialer or permission denied");
    }
  }

  Widget _buildInfoItem({
    required BuildContext context,
    required Widget icon,
    required Widget content,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 24.w,
          height: 24.w,
          child: icon,
        ),
        SizedBox(width: 8.w),
        Expanded(child: content),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool hasDelivery = deliveryDetails.isNotEmpty;

    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Single Row with Two Columns
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Left Column
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Customer Name
                    _buildInfoItem(
                      context: context,
                      icon: Assets.icons.profileIcon.svg(
                        colorFilter: ColorFilter.mode(AppColors.mainColor, BlendMode.srcIn),
                        width: 20.w,
                        height: 20.w,
                      ),
                      content: Text(
                        customerName,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w500,
                          color: AppColors.mainTextColor,
                          fontSize: 14.sp,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    SizedBox(height: 20.h),

                    // Address
                    _buildInfoItem(
                      context: context,
                      icon: Assets.icons.location.svg(
                        width: 20.w,
                        height: 20.w,
                      ),
                      content: GestureDetector(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => MapScreen(
                                latitude: latitude,
                                longitude: longitude,
                              ),
                            ),
                          );
                        },
                        child: Text(
                          '$address, $street, ${LocaleKeys.building.tr()} $building, ${LocaleKeys.floor.tr()} $floor, ${LocaleKeys.apartment.tr()} $apartment',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w500,
                            color: AppColors.mainColor,
                            fontSize: 14.sp,
                            decoration: TextDecoration.underline,
                          ),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              SizedBox(width: 16.w),

              // Right Column
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Phone Number
                    _buildInfoItem(
                      context: context,
                      icon: Assets.icons.phoneIcon.svg(
                        width: 20.w,
                        height: 20.w,
                      ),
                      content: GestureDetector(
                        onTap: () async {
                          _makePhoneCall(phoneNumber);
                        },
                        child: Text(
                          phoneNumber,
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            decoration: TextDecoration.underline,
                            fontWeight: FontWeight.w500,
                            color: AppColors.mainColor,
                            fontSize: 14.sp,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    SizedBox(height: 20.h),

                    // Delivery Details
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 30.w,
                          height: 30.w,
                          child: Assets.icons.delivary.svg(
                            width: 30.w,
                            height: 35.w,
                          ),
                        ),
                        SizedBox(width: 8.w),
                        Expanded(
                          child: Text(
                            hasDelivery ? deliveryDetails : LocaleKeys.not_assigned_yet.tr(),
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w500,
                              color: hasDelivery ? AppColors.mainTextColor : Colors.grey,
                              fontSize: 14.sp,
                              fontStyle: hasDelivery ? FontStyle.normal : FontStyle.italic,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
