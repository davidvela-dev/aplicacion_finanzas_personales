import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:aplicacion_finanzas_personales/firebase_options.dart';
import 'package:aplicacion_finanzas_personales/main.dart';
import 'package:aplicacion_finanzas_personales/services/estado_cuenta.dart';
import 'package:aplicacion_finanzas_personales/viewmodels/finanzas_provider.dart';

import 'package:firebase_core/firebase_core.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
      'Registro, importación sin duplicados y aislamiento con emuladores',
      (tester) async {
    const host = String.fromEnvironment(
      'SALDO_EMULATOR_HOST',
      defaultValue: '127.0.0.1',
    );
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    final auth = FirebaseAuth.instance;
    final db = FirebaseFirestore.instance;
    await auth.useAuthEmulator(host, 9194);
    db.useFirestoreEmulator(host, 8184);
    await auth.signOut();
    await tester.pumpWidget(const SaldoApp());
    await tester.pumpAndSettle();
    expect(find.text('Iniciar sesión'), findsOneWidget);
    final correo =
        'prueba-${DateTime.now().microsecondsSinceEpoch}@example.test';
    final cred = await auth.createUserWithEmailAndPassword(
      email: correo,
      password: 'Prueba-local-123',
    );
    final uid = cred.user!.uid;
    final datos = FinanzasProvider()..bind(uid);
    final bytes = Uint8List.fromList(
      utf8.encode(
        'Fecha,Concepto,Monto\n2026-11-02,Beca,500\n2026-11-03,Bus,-20',
      ),
    );
    final filas = EstadoCuenta.leerCsv(bytes);
    expect(await datos.importar(filas), 2);
    expect(await datos.importar(filas), 0);
    await datos.guardarPresupuesto('Transporte', 100);
    await datos.recargar();
    final perfil = db.collection('usuarios').doc(uid);
    const red = GetOptions(source: Source.server);
    expect((await perfil.collection('movimientos').get(red)).docs.length, 2);
    expect(
      (await perfil.collection('presupuestos').doc('Transporte').get(red))
          .data()?['monto'],
      100,
    );
    await datos.actualizarMovimiento(filas.last.copyWith(monto: 25));
    expect(await datos.importar(filas), 0);
    expect(
      (await perfil.collection('movimientos').doc(filas.last.id).get(red))
          .data()?['monto'],
      25,
    );
    await datos.eliminarMovimiento(filas.last.id!);
    expect((await perfil.collection('movimientos').get(red)).docs.length, 1);
    datos.dispose();
    await auth.createUserWithEmailAndPassword(
      email: 'otra-$correo',
      password: 'Prueba-local-456',
    );
    await expectLater(
      perfil.collection('movimientos').get(red),
      throwsA(
        isA<FirebaseException>()
            .having((e) => e.code, 'code', 'permission-denied'),
      ),
    );
    await auth.signOut();
  });
}
