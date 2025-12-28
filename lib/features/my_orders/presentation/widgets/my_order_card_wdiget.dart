import 'package:bakeDelivary/gen/assets.gen.dart';
import 'package:bakeDelivary/generated/locale_keys.g.dart';
import 'package:bakeDelivary/shared_widgets/buttons/elevated_btn_widget.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:bakeDelivary/core/utils/app_colors.dart';
import 'package:intl/intl.dart';

class MyOrderCardWidget extends StatelessWidget {
  final String text;
  final String? subText;
  final VoidCallback onPressed;

  const MyOrderCardWidget({
    super.key,
    required this.text,
    this.subText,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(vertical: 12.h, horizontal: 16.w),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.stroke, width: 0.2), // Border color
        borderRadius: BorderRadius.circular(15.r), // Circular border
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Icon
          Assets.images.orderIcon.image(width: 52.w,height: 52.w),
          SizedBox(width: 12.w),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Main text
                Text(
                  text,
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    fontSize: 16.sp,
                    fontWeight: FontWeight.w500,
                    color: AppColors.mainTextColor,
                  ),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,  // Ensures truncation
                ),
                if (subText != null && subText!.isNotEmpty) ...[
                  SizedBox(height: 4.h),
                  Text(
                    _formatDateTime(subText!),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w400,
                      color: AppColors.hintColor,
                    ),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                ],
              ],
            ),
          ),
          SizedBox(width: 12.w),

          // Custom Elevated Button
          CustomElevatedButtonWidget(
            btnWidth: 80.w,
            btnHeight: 40.h,
            text: LocaleKeys.details.tr(),
            onPressed: onPressed,
            textStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: AppColors.mainTextColor,
              fontWeight: FontWeight.w300,
              fontSize: 12.sp,
            ),
            style: ElevatedButton.styleFrom(
              elevation: 0,
              padding: EdgeInsets.zero,
              backgroundColor: AppColors.white, // ✅ Set white background
              side: BorderSide(
                color: AppColors.mainTextColor,
                width: 1,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(30),
              ),
            ),
          )


        ],
      ),
    );
  }

  /// Format date/time string to always show date and time
  String _formatDateTime(String dateTime) {
    try {
      // Try to parse as full DateTime
      final parsedDate = DateTime.parse(dateTime);
      final formatter = DateFormat("dd/MM/yyyy h:mm a");
      return formatter.format(parsedDate);
    } catch (_) {
      // If parsing fails, check if it's already formatted or just return as is
      // If it contains date pattern (dd/MM/yyyy), return as is
      if (dateTime.contains('/') && dateTime.length > 10) {
        return dateTime; // Already has date
      }
      // Otherwise, try to parse as time and combine with today's date
      try {
        final timePattern = RegExp(r'(\d{1,2}):(\d{2})\s*(AM|PM|am|pm)');
        final match = timePattern.firstMatch(dateTime);
        if (match != null) {
          // Extract time components
          int hour = int.parse(match.group(1)!);
          int minute = int.parse(match.group(2)!);
          final period = match.group(3)!.toUpperCase();
          
          // Convert to 24-hour format
          if (period == 'PM' && hour != 12) {
            hour += 12;
          } else if (period == 'AM' && hour == 12) {
            hour = 0;
          }
          
          // Combine with today's date
          final now = DateTime.now();
          final combinedDate = DateTime(now.year, now.month, now.day, hour, minute);
          final formatter = DateFormat("dd/MM/yyyy h:mm a");
          return formatter.format(combinedDate);
        }
      } catch (_) {
        // If all parsing fails, return original string
      }
      return dateTime;
    }
  }
}
