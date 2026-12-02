import 'dart:io';
import 'package:path_provider/path_provider.dart';

class ProfilePhotoService {
  static Future<File> guardar(File origen) async {
    final dir = await getApplicationDocumentsDirectory();
    return origen.copy(
      '${dir.path}/perfil_${DateTime.now().microsecondsSinceEpoch}.jpg',
    );
  }

  // Las instalaciones de iOS pueden cambiar de directorio al actualizarse.
  static Future<File?> buscar(String? ruta) async {
    if (ruta == null) return null;
    final nombre = ruta.split('/').last;
    if (!RegExp(r'^perfil_\d+\.jpg$').hasMatch(nombre)) return null;
    final dir = await getApplicationDocumentsDirectory();
    final foto = File('${dir.path}/$nombre');
    return await foto.exists() ? foto : null;
  }

  static Future<void> eliminar(String? ruta) async {
    final foto = await buscar(ruta);
    if (foto != null) await foto.delete();
  }
}
