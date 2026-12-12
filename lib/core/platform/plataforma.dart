import 'package:flutter/foundation.dart';

/// Funciones que dependen del puente nativo de Android: Health Connect,
/// recordatorios y notificaciones programadas, cronómetro en la pantalla de
/// bloqueo, vibración guiada, ícono por tema y actualizaciones desde GitHub.
/// En iOS esas partes no se muestran, en lugar de ofrecer botones sin efecto.
bool get funcionesAndroid => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

/// Edición para tiendas (`--dart-define=NB_STORE=true`): la tienda entrega las
/// actualizaciones, así que el comprobador y el descargador de APK no existen.
const bool edicionTienda = bool.fromEnvironment('NB_STORE');

/// El actualizador directo solo vive en la distribución directa para Android.
bool get actualizadorDirecto => funcionesAndroid && !edicionTienda;
