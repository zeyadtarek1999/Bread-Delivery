import 'package:bakeDelivary/gen/assets.gen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:bakeDelivary/core/utils/app_colors.dart';

class UserInfoContainer extends StatelessWidget {
  final String userName;
  final String selectedBranchName;
  final VoidCallback onBranchPressed;
  final VoidCallback onPressed;
  final String role;

  const UserInfoContainer({
    Key? key,
    required this.userName,
    required this.selectedBranchName,
    required this.onBranchPressed,
    required this.onPressed,
    required this.role,
  }) : super(key: key);

  bool get showBranchInfo => role == 'manager' || role == 'delivery' || role == 'owner';
  bool get isOwner => role == 'owner';

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 12.h),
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
                    userName,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      fontSize: 16.sp,
                      fontWeight: FontWeight.w500,
                      color: AppColors.white,
                    ),
                  ),
                  if (showBranchInfo) ...[
                    SizedBox(height: 4.h),
                    GestureDetector(
                      onTap: isOwner ? onBranchPressed : null,
                      behavior: HitTestBehavior.opaque,
                      child: Row(
                        children: [
                          Assets.icons.homeIcon2.svg(color: AppColors.mainColor),
                          SizedBox(width: 8.w),
                          Text(
                            selectedBranchName,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              fontSize: 12.sp,
                              fontWeight: FontWeight.w300,
                              color: AppColors.white,
                            ),
                          ),
                          if (isOwner)
                            Icon(Icons.arrow_drop_down, color: AppColors.white),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            GestureDetector(
              onTap: onPressed,
              child: Assets.icons.logoutIcon.svg(),
            ),
          ],
        ),
      ),
    );
  }
}
