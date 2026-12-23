// The phone's course cache: a folder per account in the app's support directory, so the
// course opens offline after the first load (course_cache_device.dart).

import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import 'course_source.dart';

/// The course cache of [uid] on this device.
Future<CourseCache> deviceCourseCache(String uid) async {
  final base = await getApplicationSupportDirectory();
  return DirectoryCourseCache(Directory('${base.path}/course/$uid'));
}

/// A [CourseCache] in a folder. Each path is a file under [dir].
class DirectoryCourseCache implements CourseCache {
  DirectoryCourseCache(this.dir);

  final Directory dir;

  @override
  bool get keepsOffline => true;

  File _file(String path) => File('${dir.path}/$path');

  @override
  Future<Uint8List?> read(String path) async {
    final file = _file(path);
    return await file.exists() ? file.readAsBytes() : null;
  }

  @override
  Future<void> write(String path, Uint8List bytes) async {
    final file = _file(path);
    await file.parent.create(recursive: true);
    // Write beside, then rename over, so a write cut short keeps the old copy.
    final part = File('${file.path}.part');
    await part.writeAsBytes(bytes, flush: true);
    await part.rename(file.path);
  }

  @override
  Future<void> delete(String path) async {
    final file = _file(path);
    if (await file.exists()) await file.delete();
  }
}
