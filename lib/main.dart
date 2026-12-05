import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'naqsh_theme.dart';
import 'screens_home.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: NC.ink,
    systemNavigationBarColor: NC.ink,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarIconBrightness: Brightness.light,
  ));
  runApp(const NaqshApp());
}

class NaqshApp extends StatelessWidget {
  const NaqshApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: S.appName,
      debugShowCheckedModeBanner: false,
      theme: buildNaqshTheme(),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [
        DefaultMaterialLocalizations.delegate,
        DefaultWidgetsLocalizations.delegate,
      ],
      builder: (context, child) {
        // احترام إيقاف الحركة في النظام: الحركة تصير صفرًا بدل ما تتشال
        NM.reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
        return Directionality(textDirection: TextDirection.rtl, child: child!);
      },
      home: const SplashScreen(),
    );
  }
}
