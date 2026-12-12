import 'dart:convert';
import 'dart:html' as html;

Future<void> exportCsvForWeb(String csv) async {
  final bytes = utf8.encode('\ufeff$csv');
  final blob = html.Blob([bytes], 'text/csv;charset=utf-8');
  final url = html.Url.createObjectUrlFromBlob(blob);
  final anchor = html.AnchorElement(href: url)
    ..setAttribute('download', 'giao_dich.csv')
    ..click();
  html.Url.revokeObjectUrl(url);
}
