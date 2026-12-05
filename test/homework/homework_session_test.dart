// Copyright 2025 BenderBlog Rodriguez and contributors.
// Copyright 2025 Traintime PDA authors.
// SPDX-License-Identifier: MPL-2.0
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watermeter/repository/ids_session/homework_session.dart';
import 'homework_source_test.dart' as fixture;

void main() {
  test('仅发送GET且跟随合法课程跳转，不请求作业提交接口', () async {
    final requests = <RequestOptions>[];
    final client = Dio();
    client.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          requests.add(options);
          final path = options.uri.path;
          if (path == '/courselist/opencoursenewfy') {
            handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 302,
                headers: Headers.fromMap({
                  'location': [
                    'https://mooc2-ans.chaoxing.com/mooc2-ans/mycourse/stu',
                  ],
                }),
              ),
            );
            return;
          }
          handler.resolve(
            Response(
              requestOptions: options,
              statusCode: 200,
              data: switch (path) {
                '/courselist/study' => fixture.catalog,
                '/mooc2-ans/mycourse/stu' => fixture.course,
                '/mooc2/work/list' => fixture.modern,
                '/work/getAllWork' => fixture.legacy,
                _ => throw StateError('Unexpected request'),
              },
            ),
          );
        },
      ),
    );
    final session = HomeworkSession(
      client: client,
      authenticate: () async {},
      isCurrent: () => true,
    );
    expect((await session.load()).items.length, 1);
    expect(requests.every((r) => r.method == 'GET'), isTrue);
  });
  test('不可信跳转不被请求，失败只尝试三轮并重新认证一次', () async {
    final requests = <String>[];
    var logins = 0;
    final client = Dio();
    client.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          requests.add(options.uri.host);
          handler.resolve(
            Response(
              requestOptions: options,
              statusCode: 302,
              headers: Headers.fromMap({
                'location': ['https://example.com/steal'],
              }),
            ),
          );
        },
      ),
    );
    final session = HomeworkSession(
      client: client,
      authenticate: () async {
        logins++;
      },
      isCurrent: () => true,
    );
    await expectLater(session.load(), throwsFormatException);
    expect(requests, List.filled(3, 'fycourse.fanya.chaoxing.com'));
    expect(logins, 2);
  });
  test('账号切换后不继续请求或重新认证', () async {
    var current = true;
    var requests = 0;
    var logins = 0;
    final client = Dio();
    client.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          requests++;
          current = false;
          handler.resolve(
            Response(
              requestOptions: options,
              statusCode: 200,
              data: fixture.catalog,
            ),
          );
        },
      ),
    );
    final session = HomeworkSession(
      client: client,
      authenticate: () async {
        logins++;
      },
      isCurrent: () => current,
    );
    await expectLater(session.load(), throwsStateError);
    expect(requests, 1);
    expect(logins, 1);
  });
}
