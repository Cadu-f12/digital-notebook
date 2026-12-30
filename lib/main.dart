import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import 'firebase_options.dart';
import 'repositories/auth_repository.dart';
import 'repositories/authorization_repository.dart';
import 'services/authentication_service.dart';
import 'views/cubits/controllers/authentication_cubit.dart';
import 'views/screens/records_placeholder_screen.dart';
import 'views/widgets/authentication_gate.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  final authentication = AuthenticationService(
    authRepository: FirebaseAuthRepository(FirebaseAuth.instance),
    authorizationRepository: FirestoreAuthorizationRepository(
      FirebaseFirestore.instance,
    ),
  );
  runApp(
    MyApp(
      home: BlocProvider(
        create: (_) => AuthenticationCubit(authentication)..initialize(),
        child: AuthenticationGate(
          authorizedBuilder: (_) => const RecordsPlaceholderScreen(),
        ),
      ),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key, required this.home});

  final Widget home;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Caderno Digital',
      debugShowCheckedModeBanner: false,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      supportedLocales: const [Locale('pt', 'BR')],
      theme: ThemeData(colorSchemeSeed: const Color(0xFF3158BE)),
      home: home,
    );
  }
}
