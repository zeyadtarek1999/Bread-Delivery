import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:bakeDelivary/config/routes/app_routes.dart';
import 'package:bakeDelivary/core/utils/app_colors.dart';
import 'package:bakeDelivary/features/on_boarding/presentation/manager/on_boarding_cubit.dart';
import 'package:bakeDelivary/gen/assets.gen.dart';
import 'package:bakeDelivary/generated/locale_keys.g.dart';
import 'package:bakeDelivary/injection_container.dart';
import 'package:bakeDelivary/shared_widgets/buttons/elevated_btn_widget.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

class OnBoardingScreen extends StatefulWidget {
  @override
  State<OnBoardingScreen> createState() => _OnBoardingScreenState();
}

class _OnBoardingScreenState extends State<OnBoardingScreen> {
  @override
  void initState() {

    getIt<OnBoardingCubit>().checkIfLoggedIn(context);
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => getIt<OnBoardingCubit>(),
      child: Scaffold(
        body: Container(
          decoration: BoxDecoration(
            image: DecorationImage(
              image: Assets.images.onboarding.provider(),
              fit: BoxFit.cover,
            ),
          ),
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 30.w, vertical: 80.h),
            color: Colors.black.withOpacity(0.5),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [

                SizedBox(height: 10.h),
                Builder(
                  builder: (context) {
                    // Get screen width in logical pixels
                    final screenWidth = MediaQuery.of(context).size.width;
                    
                    // Calculate font size as percentage of screen width
                    // Formula: font size = screen width * scaling factor
                    // For "Bread Delivery", use ~8-10% of screen width
                    // Convert to logical pixels and clamp between reasonable values
                    final baseFontSize = screenWidth * 0.085; // 8.5% of screen width
                    final calculatedFontSize = baseFontSize.clamp(28.0, 52.0);
                    
                    return Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: 20.w),
                          child: Text(
                            'Bread Delivery',
                            style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                                  color: AppColors.white,
                                  fontWeight: FontWeight.w600,
                                  fontSize: calculatedFontSize,
                                ),
                            textAlign: TextAlign.center,
                            maxLines: 1,
                          ),
                        ),
                      ),
                    );
                  },
                ),
                Spacer(),

          CustomElevatedButtonWidget(
            btnWidth: double.infinity,
            btnHeight: 55.h,
            text: LocaleKeys.login.tr(),
            onPressed: () =>
                Navigator.pushNamed(context, AppRoutes.signInTypeScreen),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.mainColor,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(30.r),
              ),
            ),
            textStyle: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: AppColors.white,
                fontSize: 16.sp,
                fontWeight: FontWeight.w600),
          ),

          SizedBox(height: 30.h),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
