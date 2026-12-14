import 'dart:convert';
import 'dart:html' as html;

Future<void> exportCsvForWeb(String csv, {required bool backup}) async {
  final bytes = utf8.encode(backup ? csv : '\ufeff$csv');
  final blob = html.Blob([
    bytes,
  ], backup ? 'application/json' : 'text/csv;charset=utf-8');
  final url = html.Url.createObjectUrlFromBlob(blob);
  html.AnchorElement(href: url)
    ..setAttribute('download', backup ? 'doctor_dong.json' : 'giao_dich.csv')
    ..click();
  await Future<void>.delayed(const Duration(seconds: 1));
  html.Url.revokeObjectUrl(url);
}
