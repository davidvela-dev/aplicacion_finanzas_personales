import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

class DeviceService {
  StreamSubscription<String>? _cambios;
  String? _uid;
  String? _ultimoToken;
  String estado = 'Consultando permiso de notificaciones…';

  Future<void> vincular(String uid, VoidCallback actualizado) async {
    _uid = uid;
    await _cambios?.cancel();
    _ultimoToken = null;
    final perfil = FirebaseFirestore.instance.collection('usuarios').doc(uid);
    bool vigente() =>
        _uid == uid && FirebaseAuth.instance.currentUser?.uid == uid;
    Future<void> guardar(String token) async {
      if (!vigente() || token.isEmpty) return;
      await perfil.set({'deviceToken': token}, SetOptions(merge: true));
      if (!vigente()) return;
      _ultimoToken = token;
      estado = 'Dispositivo registrado';
      actualizado();
    }

    try {
      // Retirar únicamente el UUID heredado, incluso si el sistema deniega permiso.
      await FirebaseFirestore.instance.runTransaction((tx) async {
        final valor = (await tx.get(perfil)).data()?['deviceToken'];
        if (vigente() &&
            valor is String &&
            RegExp(r'^[0-9a-fA-F]{8}-(?:[0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$')
                .hasMatch(valor)) {
          tx.update(perfil, {'deviceToken': FieldValue.delete()});
        }
      });
      if (!vigente()) return;
      final messaging = FirebaseMessaging.instance;
      final permiso = await messaging.requestPermission();
      if (!vigente()) return;
      if (permiso.authorizationStatus == AuthorizationStatus.denied) {
        estado = 'Permiso desactivado en el dispositivo';
        actualizado();
        return;
      }
      _cambios = messaging.onTokenRefresh.listen((token) async {
        try {
          await guardar(token);
        } on FirebaseException {
          if (vigente()) {
            estado = 'No se pudo registrar el dispositivo';
            actualizado();
          }
        }
      });
      if (!kIsWeb &&
          defaultTargetPlatform == TargetPlatform.iOS &&
          await messaging.getAPNSToken() == null) {
        if (vigente()) {
          estado = 'Esperando registro de Apple (APNs)';
          actualizado();
        }
        return;
      }
      final token = await messaging.getToken();
      if (token != null) await guardar(token);
    } catch (_) {
      if (vigente()) {
        estado = 'Registro de notificaciones no disponible';
        actualizado();
      }
    }
  }

  Future<void> desvincular() async {
    final uid = _uid;
    final token = _ultimoToken;
    cancelar();
    if (uid == null || token == null) return;
    final perfil = FirebaseFirestore.instance.collection('usuarios').doc(uid);
    await FirebaseFirestore.instance.runTransaction((tx) async {
      if ((await tx.get(perfil)).data()?['deviceToken'] == token) {
        tx.update(perfil, {'deviceToken': FieldValue.delete()});
      }
    });
  }

  void cancelar() {
    _uid = null;
    _ultimoToken = null;
    _cambios?.cancel();
    _cambios = null;
  }
}
