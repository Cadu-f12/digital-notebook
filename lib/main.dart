import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'firebase_options.dart';
import 'repositories/approval_preferences.dart';
import 'repositories/auth_repository.dart';
import 'repositories/authorization_repository.dart';
import 'repositories/column_order_preferences.dart';
import 'repositories/sales_records_repository.dart';
import 'services/authentication_service.dart';
import 'services/reporting_service.dart';
import 'services/sale_mutation_service.dart';
import 'services/sales_records_service.dart';
import 'services/store_calendar.dart';
import 'views/cubits/controllers/authentication_cubit.dart';
import 'views/cubits/controllers/sale_actions_cubit.dart';
import 'views/cubits/controllers/sales_records_cubit.dart';
import 'views/cubits/states/authentication_states.dart';
import 'views/screens/sales_records_screen.dart';
import 'views/widgets/authentication_gate.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  final firestore = FirebaseFirestore.instance;
  final preferences = SharedPreferencesAsync();
  final sales = SaleRepository(firestore);
  final employees = EmployeeRepository(firestore);
  final methods = PaymentMethodRepository(firestore);
  final calendar = StoreCalendar();
  final authentication = AuthenticationService(
    authRepository: FirebaseAuthRepository(FirebaseAuth.instance),
    authorizationRepository: FirestoreAuthorizationRepository(firestore),
    approvals: LocalApprovalPreferences(preferences),
  );
  final records = SalesRecordsService(
    calendar: calendar,
    watchSales: sales.watchSoldBetween,
    watchEmployees: employees.watchAll,
    watchPaymentMethods: methods.watchAll,
  );
  final reporting = ReportingService(
    calendar: calendar,
    watchSoldBetween: sales.watchSoldBetween,
    watchEmployees: employees.watchAll,
    watchPaymentMethods: methods.watchAll,
    watchEmployeeHistory: sales.watchEmployeeHistory,
  );
  final columnOrder = LocalColumnOrderPreferences(preferences);
  final mutations = SaleMutationService(sales, calendar);
  runApp(
    MyApp(
      home: BlocProvider(
        create: (_) => AuthenticationCubit(authentication)..initialize(),
        child: AuthenticationGate(
          authorizedBuilder: (context) {
            final auth = context.read<AuthenticationCubit>();
            final session = auth.state as AuthenticationAuthorizedState;
            return MultiBlocProvider(
              key: ValueKey((session.uid, session.employeeId)),
              providers: [
                BlocProvider(
                  create: (_) =>
                      SalesRecordsCubit(records, columnOrder)..initialize(),
                ),
                BlocProvider(create: (_) => SaleActionsCubit(mutations)),
              ],
              child: SalesRecordsScreen(
                verifiedEmployeeId: session.employeeId,
                onVerifyAuthorization: auth.verifyAuthorization,
                reporting: reporting,
              ),
            );
          },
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
