// Copyright 2025 BenderBlog Rodriguez and contributors.
// Copyright 2025 Traintime PDA authors.
// SPDX-License-Identifier: MPL-2.0
import 'package:dio/dio.dart';
import 'dart:math';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:watermeter/repository/homework_source.dart';
import 'package:watermeter/repository/ids_session/ids_session.dart';
import 'package:watermeter/repository/ids_session/learning_session.dart';
import 'package:watermeter/repository/network_client.dart';
import 'package:watermeter/repository/preference.dart' as preference;

class HomeworkSession {
  final Dio client;
  final Future<void> Function() authenticate;
  final bool Function() isCurrent;
  final bool paceRequests;
  HomeworkSession({
    required this.client,
    required this.authenticate,
    required this.isCurrent,
    this.paceRequests = false,
  });

  factory HomeworkSession.forAccount(
    String account, {
    bool Function()? isScopeCurrent,
  }) {
    // Reuse the app's IDS cookie store, without logging personal responses or tokens.
    final client = Dio(
      BaseOptions(
        headers: {'User-Agent': NetworkClients.defaultUserAgent},
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 30),
        followRedirects: false,
        validateStatus: (status) =>
            status != null && status >= 200 && status < 400,
      ),
    );
    client.interceptors.add(
      CookieManager(NetworkClients.idsCookieJar, ignoreInvalidCookies: true),
    );
    return HomeworkSession(
      client: client,
      paceRequests: true,
      authenticate: LearningSession().loginLearningSession,
      isCurrent: () =>
          !offline &&
          (isScopeCurrent?.call() ?? true) &&
          preference.getString(preference.Preference.idsAccount) == account,
    );
  }

  void _checkCurrent() {
    if (!isCurrent()) throw StateError('登录账号已变化或当前处于离线模式');
  }

  Future<String> _read(Uri initial) async {
    var uri = initial;
    for (var hop = 0; hop < 10; hop++) {
      _checkCurrent();
      validateHomeworkReadUri(uri);
      if (paceRequests) {
        await Future<void>.delayed(
          Duration(milliseconds: 250 + Random().nextInt(250)),
        );
        _checkCurrent();
      }
      final response = await client.getUri<String>(
        uri,
        options: Options(
          responseType: ResponseType.plain,
          followRedirects: false,
        ),
      );
      _checkCurrent();
      if (response.statusCode! >= 300) {
        final location = response.headers.value('location');
        if (location == null) throw const FormatException('作业跳转地址缺失');
        uri = uri.resolve(location);
        continue;
      }
      return response.data ?? '';
    }
    throw const FormatException('作业页面跳转次数过多');
  }

  Future<HomeworkSnapshot> load() async {
    try {
      _checkCurrent();
      await authenticate();
      for (var attempt = 0; attempt < 3; attempt++) {
        _checkCurrent();
        try {
          return await HomeworkSource(read: _read).load();
        } catch (_) {
          _checkCurrent();
          if (attempt == 2) rethrow;
          if (paceRequests) {
            await Future<void>.delayed(
              Duration(
                milliseconds: 1000 * (1 << attempt) + Random().nextInt(1000),
              ),
            );
            _checkCurrent();
          }
          if (attempt == 1) await authenticate();
        }
      }
      throw StateError('作业同步失败');
    } finally {
      client.close();
    }
  }
}
