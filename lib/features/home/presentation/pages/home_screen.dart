import 'package:bakeDelivary/config/routes/app_routes.dart';
import 'package:bakeDelivary/core/utils/app_colors.dart';
import 'package:bakeDelivary/features/home/presentation/widgets/order_cart_widget.dart';
import 'package:bakeDelivary/features/home/presentation/widgets/user_info_contianer.dart';
import 'package:bakeDelivary/gen/assets.gen.dart';
import 'package:bakeDelivary/generated/locale_keys.g.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:bakeDelivary/injection_container.dart';
import 'package:bakeDelivary/features/home/presentation/manager/home_cubit.dart';
import 'package:bakeDelivary/features/profile/presentation/manager/profile_cubit.dart';
import 'dart:async';

import '../../../../core/app_constants/local_cache_keys.dart';
import '../../../../core/helpers/shared_prefrences.dart';
import '../../domain/entities/all_product_entity.dart';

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

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String? role;

  @override
  void initState() {
    super.initState();
    // initial boot
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    final homeCubit = getIt<HomeCubit>();

    // Load profile in parallel
    final profileFuture = getIt<ProfileCubit>().loadProfile();

    // Load role from cache
    final cachedRole = await getIt<CacheHelper>().getData(key: AppLocalCacheKey.role);
    setState(() => role = (cachedRole as String?) ?? '');

    // If owner: fetch branches first and pick default
    if (role == 'owner') {
      await homeCubit.fetchOwnerBranches();
      if (homeCubit.ownerBranches.isNotEmpty && homeCubit.selectedBranch == null) {
        homeCubit.setSelectedBranch(homeCubit.ownerBranches.first);
      }
    }

    // Fetch orders according to role
    await homeCubit.fetchOrdersAccordingToRole();

    // Optionally: any role-based navigation checks
    homeCubit.checkRoleAndNavigate(context);

    // Ensure profile finished
    await profileFuture;
  }

  /// Pull-to-refresh handler
  Future<void> _onRefresh() async {
    final homeCubit = getIt<HomeCubit>();

    // Refresh profile + role
    await getIt<ProfileCubit>().loadProfile();
    final cachedRole = await getIt<CacheHelper>().getData(key: AppLocalCacheKey.role);
    setState(() => role = (cachedRole as String?) ?? '');

    if (role == 'owner') {
      await homeCubit.fetchOwnerBranches();
      if (homeCubit.ownerBranches.isNotEmpty && homeCubit.selectedBranch == null) {
        homeCubit.setSelectedBranch(homeCubit.ownerBranches.first);
      }
    }

    // Always refetch orders for current role/branch
    await homeCubit.fetchOrdersAccordingToRole();
  }

  String formatDate(String date) {
    try {
      final parsedDate = DateTime.parse(date);
      final formatter = DateFormat("dd/MM/yyyy h:mm a");
      return formatter.format(parsedDate);
    } catch (_) {
      return 'Invalid date';
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<HomeCubit, HomeState>(
      builder: (context, state) {
        final homeCubit = getIt<HomeCubit>();
        final profile = getIt<ProfileCubit>().profileData;

        // Choose orders list based on role
        final effectiveRole = role ?? '';
        List<OrderDetailsEntity> orders = effectiveRole == 'owner'
            ? homeCubit.processingOrders
            : effectiveRole == 'manager'
            ? homeCubit.managerOrders
            : homeCubit.processingOrders;
        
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

        final selectedBranch = homeCubit.selectedBranch;

        // Page-level loading
        final isLoading = state is HomeLoading || role == null;

        if (isLoading) {
          return Scaffold(
            body: Center(
              child: CircularProgressIndicator(color: AppColors.mainColor),
            ),
          );
        }

        if (state is HomeError) {
          return Scaffold(
            body: SafeArea(
              child: RefreshIndicator(
                color: AppColors.mainColor,
                backgroundColor: Colors.white,
                onRefresh: _onRefresh,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 24.h),
                  children: [
                    Center(child: Assets.images.emptyOrder.image()),
                  ],
                ),
              ),
            ),
          );
        }

        return Scaffold(
          body: SafeArea(
            child: RefreshIndicator(
              color: AppColors.mainColor,
              backgroundColor: Colors.white,
              onRefresh: _onRefresh,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16.w),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // header
                      SizedBox(height: 12.h),
                      UserInfoContainer(
                        userName: profile?.name ?? '',
                        role: role!,
                        selectedBranchName: role == 'owner' ? selectedBranch?.name ??'' : profile?.branchName ?? '',
                        onBranchPressed: () {
                          showModalBottomSheet(
                            context: context,
                            backgroundColor: AppColors.containerColor,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.vertical(top: Radius.circular(16.r)),
                            ),
                            builder: (_) {
                              return Padding(
                                padding: EdgeInsets.all(16.r),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: homeCubit.ownerBranches.map((branch) {
                                    return ListTile(
                                      title: Text(branch.name, style: TextStyle(color: Colors.white)),
                                      onTap: () {
                                        Navigator.pop(context);
                                        homeCubit.setSelectedBranch(branch);
                                      },
                                    );
                                  }).toList(),
                                ),
                              );
                            },
                          );
                        },
                        onPressed: () {
                          getIt<ProfileCubit>().logout(context);
                        },
                      ),

                      SizedBox(height: 20.h),

                      // orders section
                      if (orders.isEmpty) ...[
                        SizedBox(height: 40.h),
                        FadeIn(
                          delay: 200,
                          child: Center(child: Assets.images.emptyOrder.image()),
                        ),
                        SizedBox(height: 40.h),
                      ] else ...[
                        ListView.separated(
                          separatorBuilder: (context, index) => SizedBox(height: 20.h),
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: orders.length,
                          itemBuilder: (context, index) {
                            final order = orders[index];
                            // Always format with date and time - prioritize createdAt, fallback to time
                            String? formattedTime;
                            if (order.createdAt != null) {
                              formattedTime = formatDate(order.createdAt!);
                            } else if (order.time != null) {
                              // Try to parse order.time, if it fails, format it
                              try {
                                final parsedDate = DateTime.parse(order.time!);
                                formattedTime = formatDate(order.time!);
                              } catch (_) {
                                // If order.time is just time (e.g., "2:30 PM"), use it as is or format
                                formattedTime = order.time;
                              }
                            }
                            return FadeInSlide(
                              delay: Duration(milliseconds: 100 + (index * 50)),
                              child: OrderCartWidget(
                                text: '${LocaleKeys.order.tr()} ${order.id}',
                                subText: formattedTime,
                                onPressed: () {
                                  Navigator.pushNamed(
                                    context,
                                    AppRoutes.orderDetailsDelivary,
                                    arguments: order.id,
                                  );
                                },
                              ),
                            );
                          },
                        ),
                        SizedBox(height: 24.h),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
