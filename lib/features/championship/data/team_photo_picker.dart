import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:touchly/core/widgets/touchly_ui.dart';

/// Photo choisie, prête à être envoyée.
class PickedTeamPhoto {
  final Uint8List bytes;
  final String contentType;
  const PickedTeamPhoto(this.bytes, this.contentType);
}

enum TeamPhotoSource { camera, gallery }

/// Prise / choix de la photo d'équipe (paquet image_picker).
///
/// - Redimensionnée (1600 px max) et compressée (JPEG qualité 82) dès la
///   prise : une photo pèse en général 150 à 500 Ko.
/// - Refusée au-delà de 2 Mo ou dans un format non pris en charge.
/// - Permissions : l'appareil photo et la galerie passent par les écrans
///   système ; un refus est expliqué à l'utilisateur.
class TeamPhotoPicker {
  TeamPhotoPicker._();

  static const int maxBytes = 2 * 1024 * 1024;
  static const _allowed = {'image/jpeg', 'image/png', 'image/webp'};

  static Future<PickedTeamPhoto?> pick(BuildContext context, TeamPhotoSource source) async {
    try {
      final file = await ImagePicker().pickImage(
        source: source == TeamPhotoSource.camera ? ImageSource.camera : ImageSource.gallery,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 82,
        preferredCameraDevice: CameraDevice.rear,
        requestFullMetadata: false,
      );
      if (file == null) return null; // annulé par l'utilisateur
      final bytes = await file.readAsBytes();
      if (!context.mounted) return null;
      return _check(context, bytes, file.mimeType ?? _mimeFromName(file.name));
    } on PlatformException catch (e) {
      debugPrint('Photo d\'équipe : ${e.code} ${e.message}');
      if (context.mounted) showTouchlySnack(context, _messageFor(e.code, source), error: true);
      return null;
    } catch (e) {
      debugPrint('Photo d\'équipe : $e');
      if (context.mounted) {
        showTouchlySnack(context, 'Impossible de récupérer la photo. Réessaie.', error: true);
      }
      return null;
    }
  }

  /// Android : si le système a fermé l'appli pendant la prise de vue,
  /// la photo est récupérée au retour.
  static Future<PickedTeamPhoto?> recoverLost(BuildContext context) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
    try {
      final lost = await ImagePicker().retrieveLostData();
      final file = lost.file;
      if (lost.isEmpty || file == null) return null;
      final bytes = await file.readAsBytes();
      if (!context.mounted) return null;
      return _check(context, bytes, file.mimeType ?? _mimeFromName(file.name));
    } catch (e) {
      debugPrint('Photo d\'équipe (récupération) : $e');
      return null;
    }
  }

  static PickedTeamPhoto? _check(BuildContext context, Uint8List bytes, String type) {
    if (!_allowed.contains(type)) {
      if (context.mounted) {
        showTouchlySnack(context, 'Format non pris en charge : choisis une photo JPEG ou PNG.', error: true);
      }
      return null;
    }
    if (bytes.isEmpty) return null;
    if (bytes.length > maxBytes) {
      if (context.mounted) {
        showTouchlySnack(context, 'Photo trop lourde (2 Mo max). Essaie une autre photo.', error: true);
      }
      return null;
    }
    return PickedTeamPhoto(bytes, type);
  }

  static String _mimeFromName(String name) {
    final n = name.toLowerCase();
    if (n.endsWith('.png')) return 'image/png';
    if (n.endsWith('.webp')) return 'image/webp';
    if (n.endsWith('.jpg') || n.endsWith('.jpeg')) return 'image/jpeg';
    if (n.endsWith('.heic') || n.endsWith('.heif')) return 'image/heic';
    return 'image/jpeg';
  }

  static String _messageFor(String code, TeamPhotoSource source) {
    switch (code) {
      case 'camera_access_denied':
        return 'Accès à l\'appareil photo refusé. Autorise-le dans Réglages › Touchly, '
            'ou choisis une photo dans ta galerie.';
      case 'photo_access_denied':
        return 'Accès aux photos refusé. Autorise-le dans Réglages › Touchly.';
      case 'no_available_camera':
        return 'Aucun appareil photo disponible sur cet appareil : choisis une photo dans la galerie.';
      default:
        return source == TeamPhotoSource.camera
            ? 'L\'appareil photo n\'a pas pu s\'ouvrir. Réessaie ou choisis une photo dans la galerie.'
            : 'La galerie n\'a pas pu s\'ouvrir. Réessaie.';
    }
  }
}
