// Copyright 2023-2025 BenderBlog Rodriguez and contributors
// Copyright 2025 Traintime PDA authors.
// SPDX-License-Identifier: MPL-2.0

import 'dart:typed_data';

import 'package:catcher_2/catcher_2.dart';
import 'package:talker_dio_logger/talker_dio_logger.dart';
import 'package:talker_flutter/talker_flutter.dart';

final log = TalkerFlutter.init();

bool _isSensitiveNetworkRequest(Uri uri) {
  if (uri.host == 'ids.xidian.edu.cn') return true;
  if (const {
    'fycourse.fanya.chaoxing.com',
    'mooc2-ans.chaoxing.com',
    'mooc1.chaoxing.com',
  }.contains(uri.host)) {
    return true;
  }
  final lowerQuery = uri.query.toLowerCase();
  return uri.queryParameters.keys.any(
        (key) => const {
          'ticket',
          'password',
          'dynamiccode',
          'authorization',
          'bfp',
        }.contains(key.toLowerCase()),
      ) ||
      lowerQuery.contains('ticket=st-');
}

final logDioAdapter = TalkerDioLogger(
  talker: log,
  settings: TalkerDioLoggerSettings(
    printRequestHeaders: true,
    printResponseHeaders: true,
    printResponseMessage: true,
    hiddenHeaders: const {
      'authorization',
      'cookie',
      'set-cookie',
      'proxy-authorization',
    },
    requestFilter: (request) => !_isSensitiveNetworkRequest(request.uri),
    responseFilter: (response) {
      // 1. 忽略特定 URL
      final url = response.requestOptions.uri.toString();
      if (_isSensitiveNetworkRequest(response.requestOptions.uri) ||
          url.contains('openSliderCaptcha.htl')) {
        return false;
      }

      // 2. 忽略二进制文件 (Uint8List)
      // 通常通过检查 response.data 的类型或 Content-Type 头部
      if (response.data is List<int> || response.data is Uint8List) {
        return false;
      }

      return true;
    },
    errorFilter: (error) =>
        !_isSensitiveNetworkRequest(error.requestOptions.uri),
  ),
);

class PDACatcher2Logger extends Catcher2Logger {
  @override
  void info(String message) {
    log.info('Custom Catcher2 Logger | Info | $message');
  }

  @override
  void fine(String message) {
    log.info('Custom Catcher2 Logger | Fine | $message');
  }

  @override
  void warning(String message) {
    log.warning('Custom Catcher2 Logger | Warning | $message');
  }

  @override
  void severe(String message) {
    log.error('Custom Catcher2 Logger | Servere | $message');
  }
}
