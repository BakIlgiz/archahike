import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';

Future<File> _file() async {
  final dir = await getApplicationDocumentsDirectory();
  return File('${dir.path}/hikes.json');
}

// Походы хранятся на телефоне, новые в начале списка.
Future<List<dynamic>> loadHikes() async {
  final f = await _file();
  if (!await f.exists()) return [];
  return jsonDecode(await f.readAsString()) as List<dynamic>;
}

Future<void> writeHikes(List<dynamic> hikes) async {
  final f = await _file();
  final tmp = File('${f.path}.tmp');
  await tmp.writeAsString(jsonEncode(hikes));
  await tmp.rename(f.path);
}
