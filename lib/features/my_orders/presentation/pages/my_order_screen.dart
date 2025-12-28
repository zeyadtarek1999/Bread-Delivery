import 'package:bakeDelivary/config/routes/app_routes.dart';
import 'package:bakeDelivary/core/app_constants/local_cache_keys.dart';
import 'package:bakeDelivary/core/helpers/shared_prefrences.dart';
import 'package:bakeDelivary/core/utils/app_colors.dart';
import 'package:bakeDelivary/features/home/domain/entities/process_order_entity.dart';
import 'package:bakeDelivary/features/home_layout/presentation/manager/home_layout_cubit.dart';
import 'package:bakeDelivary/features/my_orders/presentation/widgets/my_order_card_wdiget.dart';
import 'package:bakeDelivary/gen/assets.gen.dart';
import 'package:bakeDelivary/shared_widgets/custom_app_bar/custom_app_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:bakeDelivary/generated/locale_keys.g.dart';
import 'package:bakeDelivary/injection_container.dart';
import 'package:bakeDelivary/features/home/presentation/manager/home_cubit.dart';
import 'package:intl/intl.dart';
import 'dart:async';

import '../../../home/domain/entities/all_product_entity.dart';

// Animation widgets
class FadeIn extends StatefulWidget {
  final Widget child;
  final int delay;

  const FadeIn({
    super.key,
    required this.child,
    this.delay = 0,
  });

  @override
  State<FadeIn> createState() => _FadeInState();
}

class _FadeInState extends State<FadeIn> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOut),
    );
    
    Future.delayed(Duration(milliseconds: widget.delay), () {
      if (mounted) {
        _controller.forward();
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fadeAnimation,
      child: widget.child,
    );
  }
}

class FadeInSlide extends StatefulWidget {
  final Widget child;
  final Duration delay;

  const FadeInSlide({
    super.key,
    required this.child,
    required this.delay,
  });

  @override
  State<FadeInSlide> createState() => _FadeInSlideState();
}

class _FadeInSlideState extends State<FadeInSlide> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOut),
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.3),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));
    
    Future.delayed(widget.delay, () {
      if (mounted) {
        _controller.forward();
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fadeAnimation,
      child: SlideTransition(
        position: _slideAnimation,
        child: widget.child,
      ),
    );
  }
}

class MyOrdersScreen extends StatefulWidget {
  const MyOrdersScreen({super.key});

  @override
  State<MyOrdersScreen> createState() => _MyOrdersScreenState();
}

class _MyOrdersScreenState extends State<MyOrdersScreen> {
  String? role;

  @override
  void initState() {
    super.initState();
    final cubit = context.read<HomeCubit>();

    _initRoleAndLoadData(cubit);
  }

  Future<void> _initRoleAndLoadData(HomeCubit cubit) async {
    final cachedRole = await getIt<CacheHelper>().getData(key: AppLocalCacheKey.role);
    role = cachedRole ?? '';

    if (role == 'owner') {
      await cubit.fetchOwnerBranches();
      if (cubit.ownerBranches.isNotEmpty) {
        // Use selectedBranch from cubit if available, otherwise default to first branch
        if (cubit.selectedBranch == null) {
          cubit.setSelectedBranch(cubit.ownerBranches.first);
        }
        // Fetch completed orders for the selected branch
        await cubit.fetchOwnerOrders(branchId: cubit.selectedBranch?.id ?? cubit.ownerBranches.first.id, status: ['completed']);
      }
    } else {
      await cubit.fetchOrdersAccordingToRole(myOrdersOnly: true);
    }

    setState(() {}); // Trigger UI update
  }

  Future<void> _refreshOrders(HomeCubit cubit) async {
    if (role == 'owner') {
      if (cubit.ownerBranches.isNotEmpty) {
        await cubit.fetchOwnerBranches();
        if (cubit.selectedBranch != null) {
          await cubit.fetchOwnerOrders(branchId: cubit.selectedBranch!.id, status: ['completed']);
        }
      }
    } else {
      await cubit.fetchOrdersAccordingToRole(myOrdersOnly: true);
    }
  }

  /// Format date/time string to display both date and time in a consistent format
  String formatDateTime(String dateTime) {
    try {
      final parsedDate = DateTime.parse(dateTime);
      final formatter = DateFormat("dd/MM/yyyy h:mm a");
      return formatter.format(parsedDate);
    } catch (_) {
      // If parsing fails, return the original string for further processing in the widget
      return dateTime;
    }
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.watch<HomeCubit>();

    return WillPopScope(
      onWillPop: () async {
        context.read<HomeLayoutCubit>().goToHome();
        return false;
      },
      child: Scaffold(
        appBar: CustomAppBar(
          title: LocaleKeys.myOrders.tr(),
          onBackPressed: () => context.read<HomeLayoutCubit>().goToHome(),
        ),
        body: BlocBuilder<HomeCubit, HomeState>(
          builder: (context, state) {
            if (state is HomeLoading || role == null) {
              return Center(child: CircularProgressIndicator(color: AppColors.mainColor));
            }

            List<OrderDetailsEntity> orders = [];

            if (role == 'owner') {
              orders = cubit.ownerOrders;
            } else if (role == 'manager') {
              orders = cubit.managerOrders ;
            } else if (role == 'delivery') {
              orders = cubit.processingOrders;
            }
            
            // Sort orders from newest to oldest (descending order - most recent orders appear at the top)
            orders = List.from(orders)..sort((a, b) {
              try {
                // Parse dates: prioritize createdAt, fallback to time field
                final dateA = a.createdAt != null 
                    ? DateTime.parse(a.createdAt!) 
                    : (a.time != null ? DateTime.parse(a.time!) : DateTime(1970));
                final dateB = b.createdAt != null 
                    ? DateTime.parse(b.createdAt!) 
                    : (b.time != null ? DateTime.parse(b.time!) : DateTime(1970));
                // Return negative if dateB > dateA (newer first), positive if dateB < dateA (older first)
                return dateB.compareTo(dateA);
              } catch (_) {
                // If date parsing fails, maintain original order
                return 0;
              }
            });

            return Column(
              children: [
                if (role == 'owner' && cubit.ownerBranches.isNotEmpty)
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12.r),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.05),
                            blurRadius: 8,
                            offset: Offset(0, 4),
                          ),
                        ],
                      ),
                      child: DropdownButtonFormField<int>(
                        value: cubit.selectedBranch?.id,
                        items: cubit.ownerBranches.map((branch) {
                          return DropdownMenuItem<int>(
                            value: branch.id,
                            child: Padding(
                              padding: EdgeInsets.symmetric(vertical:0.h),
                              child: Text(
                                branch.name,
                                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                                  fontWeight: FontWeight.w500,fontSize: 17.sp,
                                  color: AppColors.mainTextColor,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                        onChanged: (value) async {
                          if (value != null) {
                            // Find the branch entity and update selectedBranch in cubit
                            final branch = cubit.ownerBranches.firstWhere((b) => b.id == value);
                            cubit.setSelectedBranch(branch);
                            // Also fetch completed orders for my orders screen
                            await cubit.fetchOwnerOrders(branchId: value, status: ['completed']);
                          }
                        },
                        decoration: InputDecoration(
                          labelText: LocaleKeys.selectBranch.tr(),
                          labelStyle: Theme.of(context).textTheme.labelMedium?.copyWith(
                            color: AppColors.hintColor,
                          ),
                          filled: true,
                          fillColor: Colors.white,
                          contentPadding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 14.h),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12.r),
                            borderSide: BorderSide.none,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12.r),
                            borderSide: BorderSide.none,
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12.r),
                            borderSide: BorderSide(color: AppColors.mainColor, width: 1.5),
                          ),
                        ),
                        icon: Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.hintColor),
                        dropdownColor: AppColors.mainColor,
                      ),
                    ),
                  ),


                if (orders.isEmpty)
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: () => _refreshOrders(cubit),
                      color: AppColors.mainColor,
                      child: SingleChildScrollView(
                        physics: AlwaysScrollableScrollPhysics(),
                        child: SizedBox(
                          height: MediaQuery.of(context).size.height * 0.7,
                          child: FadeIn(
                            delay: 200,
                            child: Center(child: Assets.images.emptyOrder.image()),
                          ),
                        ),
                      ),
                    ),
                  )
                else
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: () => _refreshOrders(cubit),
                      color: AppColors.mainColor,
                      child: ListView.separated(
                        itemCount: orders.length,
                        separatorBuilder: (_, __) => SizedBox(height: 16.h),
                        padding: EdgeInsets.all(16.w),
                        itemBuilder: (context, index) {
                          final order = orders[index];
                          // Always format with date and time - prioritize createdAt, fallback to time
                          String? formattedTime;
                          if (order.createdAt != null) {
                            formattedTime = formatDateTime(order.createdAt!);
                          } else if (order.time != null) {
                            // Try to parse order.time, if it fails, format it
                            try {
                              final parsedDate = DateTime.parse(order.time!);
                              formattedTime = formatDateTime(order.time!);
                            } catch (_) {
                              // If order.time is just time (e.g., "2:30 PM"), use it as is
                              formattedTime = order.time;
                            }
                          }
                          return FadeInSlide(
                            delay: Duration(milliseconds: 100 + (index * 50)),
                            child: MyOrderCardWidget(
                              text: '${LocaleKeys.order.tr()} ${order.id}',
                              subText: formattedTime,
                              onPressed: () {
                                Navigator.pushNamed(
                                  context,
                                  AppRoutes.myOrderDetailsDeliveryScreen,
                                  arguments: order,

                                );
                              },
                            ),
                          );
                        },
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
