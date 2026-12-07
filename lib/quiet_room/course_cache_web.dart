// The web's course cache: memory, for the page's life. The browser loads the course from
// the account on each visit (course_cache_device.dart).

import 'course_source.dart';

final Map<String, MemoryCourseCache> _byUid = {};

/// The course cache of [uid] on this page.
Future<CourseCache> deviceCourseCache(String uid) async =>
    _byUid[uid] ??= MemoryCourseCache();
