// The web's course cache: memory, for the page's life. The browser loads the course again on
// each visit: an account's own course from the account, else its materials
// (course_cache_device.dart).

import 'course_source.dart';

final Map<String, MemoryCourseCache> _byUid = {};

/// The course cache of [uid] on this page.
Future<CourseCache> deviceCourseCache(String uid) async =>
    _byUid[uid] ??= MemoryCourseCache();
