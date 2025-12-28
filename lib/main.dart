import 'package:bloc/bloc.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:bakeDelivary/features/auth/forget_password/presentation/manager/forger_pass_cubit/forget_pass_cubit.dart';
import 'package:bakeDelivary/features/cart/presentation/manager/cart_cubit.dart';
import 'package:bakeDelivary/features/profile/presentation/manager/profile_cubit.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:bakeDelivary/injection_container.dart';
import 'package:bakeDelivary/core/observers/bloc_observer.dart';
import 'package:bakeDelivary/features/home/presentation/manager/home_cubit.dart';
import 'package:bakeDelivary/features/addresses/presentation/manager/addresses_cubit.dart';
import 'app.dart';
import 'features/my_orders/presentation/manager/my_orders_cubit.dart';
import 'features/order_details/presentation/manager/order_details_cubit.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ScreenUtil.ensureScreenSize();
  Bloc.observer = MyBlocObserver();
  EasyLocalization.ensureInitialized();
  await getItInit();

  runApp(
    EasyLocalization(
      supportedLocales: const [Locale('en'), Locale('ar')],
      path: 'assets/languages',
      startLocale: const Locale('ar'),
      fallbackLocale: const Locale('ar'),
      child: MyAppWithProviders(),
    ),
  );
}

class MyAppWithProviders extends StatelessWidget {
  const MyAppWithProviders({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<HomeCubit>(
            create: (BuildContext context) => getIt<HomeCubit>()),
        BlocProvider<AddressesCubit>(
          create: (BuildContext context) => getIt<AddressesCubit>(),
        ),
        BlocProvider<CartCubit>(
          create: (BuildContext context) => getIt<CartCubit>(),
        ),
        BlocProvider<ProfileCubit>(
          create: (BuildContext context) => getIt<ProfileCubit>(),
        ),
        BlocProvider<ForgetPassCubit>(
          create: (BuildContext context) => getIt<ForgetPassCubit>(),
        ), BlocProvider<MyOrdersCubit>(
          create: (BuildContext context) => getIt<MyOrdersCubit>(),
        ),BlocProvider<OrderDetailsCubit>(
          create: (BuildContext context) => getIt<OrderDetailsCubit>(),
        ),
      ],
      child: const MyApp(),
    );
  }
}
